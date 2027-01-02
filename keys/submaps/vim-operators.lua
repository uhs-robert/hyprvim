-- keys/submaps/vim-operators.lua
-- DELETE, CHANGE, YANK operators with nested I/A/G sub-submaps, and the surround of `ys`

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local vim = require("hyprvim.vim") ---@class Vim
local motion = vim.motion
local count = vim.count
local reg = vim.registers
local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local common = require("hyprvim.keys.submaps.common")
local CharCapture = require("hyprvim.keys.submaps.char-capture")

local send = Hypr.send

local footer = common.footer()

-- Selection recipes live in vim/lib/motion/shortcuts.lua (SELECT table).
-- The AROUND submaps reuse the inner objects, so aw/ap currently behave like
-- iw/ip; true around-objects would need trailing-whitespace handling.
local SEL = motion.shortcuts.SELECT

-- [count]× sel.
local function repeated_keys(sel)
  local keys = {}
  for _ = 1, count.get() do
    keys[#keys + 1] = sel
  end
  return keys
end

-- Select [count]× sel via send_burst, then run the operator action.
local function sel_then(sel, action)
  return function() Hypr.send_burst(repeated_keys(sel), action) end
end

-- Count-insensitive: clear count, select once, then act.
local function sel1_then(sel, action)
  return function()
    count.clear()
    Hypr.send_burst({ sel }, action)
  end
end

-- Drop a command that can't be carried out, as vim does.
local function cancel()
  count.clear()
  reg.clear_pending()
  Submap.enter("NORMAL")
end

-- `gg` and `G`. With a count they would mean line N, which can be above or below the cursor, so the count cancels the
-- command.
local function to_document_edge(sel, action)
  return function()
    if count.peek() == "" and not count.has_operator_count() then return Hypr.send_burst({ sel }, action) end
    cancel()
  end
end

-- Keys that select [count] lines from the cursor's line down.
local function line_keys()
  local n = count.get()
  -- No Down is sent there, and `send_burst` would drop the whole selection with it.
  if Submap.is_in_explorer_field() then n = 1 end
  local keys = { SEL.line[1] }
  for _ = 2, n do
    keys[#keys + 1] = motion.shortcuts.VISUAL.j
  end
  keys[#keys + 1] = SEL.line[2]
  return keys
end

-- Select [count] lines, then act once, so that one register entry holds them all.
local function lines_then(action)
  return function() Hypr.send_burst(line_keys(), action) end
end

-- Digits typed after an operator. No descriptions, which keeps them out of the which-key HUD.
local function add_count_rows(rows)
  for i = 1, 9 do
    local digit = tostring(i)
    table.insert(rows, { digit, function() count.append_operator(digit) end })
  end
end

-- f, F, t, T, ; and , after an operator.
---@param rows     table[]
---@param operator FindOperator
local function add_find_rows(rows, operator)
  local find = vim.find_char.actions(operator)
  -- stylua: ignore start
  local find_rows = {
    { "f",         find.forward,       "To char on line"         },
    { "SHIFT + f", find.backward,      "To char on line, back"   },
    { "t",         find.till_forward,  "Till char on line"       },
    { "SHIFT + t", find.till_backward, "Till char on line, back" },
    { "SEMICOLON", find.next,          "Repeat f/t (;)"           },
    { "COMMA",     find.previous,      "Repeat f/t, reversed (,)" },
  }
  -- stylua: ignore end
  for _, row in ipairs(find_rows) do
    table.insert(rows, row)
  end
end

-- `0` continues a count typed after the operator, and is otherwise the start-of-line motion (`2d0` is `d0`).
local function zero_or(to_bol)
  return function()
    if count.has_operator_count() then return count.append_operator(0) end
    to_bol()
  end
end

-- Select to the count-th word end: n-1 next_word extensions, then the one-shot
-- word_end recipe (VISUAL.e can't serve here: its repeat-friendly alias of w
-- would eat the trailing space).
local function word_end_then(action)
  return function()
    local keys = {}
    for _ = 2, count.get() do
      keys[#keys + 1] = SEL.next_word
    end
    for _, s in ipairs(SEL.word_end) do
      keys[#keys + 1] = s
    end
    Hypr.send_burst(keys, action)
  end
end

--- Build and register the I/A/G sub-submaps for one operator.
--- @param op_name  string  parent submap name (e.g. "DELETE")
--- @param on_word  fun()   action for word text objects
--- @param on_para  fun()   action for paragraph text objects
--- @param on_first fun()   action for first-line goto
--- @param on_last  fun()   action for last-line goto
local function make_sub_submaps(op_name, on_word, on_para, on_first, on_last)
  local text_obj_rows = function()
    local function obj(seq, ext, action)
      return function() Hypr.send_burst(motion.object_keys(seq, ext), action) end
    end
    local word = obj(SEL.inner_word, SEL.next_word, on_word)
    local select_para = obj(SEL.inner_para, SEL.next_para, on_para)
    local function para()
      if not Submap.is_in_explorer_field() then return select_para() end
      -- No Up or Down is sent there, so the operator would act on text that was selected before, such as the name in a
      -- rename dialog. Cancel it, as vim does when it finds no text object.
      cancel()
    end
    -- stylua: ignore start
    local rows = {
      { "w",         word, "Word" },
      { "SHIFT + w", word },
      { "p",         para, "Paragraph" },
      { "SHIFT + p", para },
    }
    -- stylua: ignore end
    for _, row in ipairs(footer) do
      table.insert(rows, row)
    end
    return rows
  end

  Submap.define({
    name = op_name .. "-INSIDE",
    operator = true,
    escape = "NORMAL",
    back = op_name,
    catchall = "cancel",
    binds = text_obj_rows(),
  }).setup()

  Submap.define({
    name = op_name .. "-AROUND",
    operator = true,
    escape = "NORMAL",
    back = op_name,
    catchall = "cancel",
    binds = text_obj_rows(),
  }).setup()

  Submap.define({
    name = op_name .. "-GOTO",
    operator = true,
    escape = "NORMAL",
    back = op_name,
    catchall = "cancel",
    binds = function()
      local rows = {
        -- stylua: ignore start
        { "g",         to_document_edge(SEL.first_line, on_first), "First line" },
        { "SHIFT + g", to_document_edge(SEL.last_line, on_last),   "Last line"  },
        -- stylua: ignore end
      }
      for _, row in ipairs(footer) do
        table.insert(rows, row)
      end
      return rows
    end,
  }).setup()
end

-- ---------------------------------------------------------------------------
-- DELETE
-- ---------------------------------------------------------------------------

---@param after string  submap to switch to with the cut
---@param kind? DeleteKind
local function del(after, kind)
  return function(command) reg.handle_delete(after, command, nil, kind) end
end

local LINEWISE = { linewise = true }

local function delete_line(command)
  if not Submap.may_edit() then return end
  del("NORMAL", LINEWISE)(command)
  send("", "BackSpace")
  send("", "DOWN")
end

Submap.define({
  name = "DELETE",
  operator = true,
  escape = "NORMAL",
  back = "previous",
  catchall = "cancel",
  binds = function()
    local rows = {
      -- stylua: ignore start
      { "w",         sel_then(SEL.next_word, del("NORMAL")), "Next word" },
      { "SHIFT + w", sel_then(SEL.next_word, del("NORMAL")) },
      { "e",         word_end_then(del("NORMAL")), "Next end of word" },
      { "SHIFT + e", word_end_then(del("NORMAL")) },
      { "b",         sel_then(SEL.prev_word, del("NORMAL")), "Prev word" },
      { "SHIFT + b", sel_then(SEL.prev_word, del("NORMAL")) },
      { "d",         lines_then(delete_line), "Delete line" },
      { "SHIFT + 4", sel1_then(SEL.to_eol, del("NORMAL")), "End of line"   },
      { "SHIFT + 6", sel1_then(SEL.to_bol, del("NORMAL")), "Start of line" },
      { "0",         zero_or(sel1_then(SEL.to_bol, del("NORMAL"))), "Start of line" },
      { "SHIFT + g", to_document_edge(SEL.last_line, del("NORMAL", LINEWISE)), "Last line" },
      { "m",         function() count.clear() vim.marks.set_after("NORMAL") vim.marks.enter_delete() end, "+Delete Mark" },
      { "i",         function() Submap.enter("DELETE-INSIDE") end, "+Inner" },
      { "SHIFT + i", function() Submap.enter("DELETE-INSIDE") end },
      { "a",         function() Submap.enter("DELETE-AROUND") end, "+Around" },
      { "SHIFT + a", function() Submap.enter("DELETE-AROUND") end },
      { "g",         function() Submap.enter("DELETE-GOTO") end, "+Go" },
      -- stylua: ignore end
    }
    add_find_rows(rows, { key = "d", return_mode = "NORMAL", apply = del("NORMAL") })
    add_count_rows(rows)
    for _, row in ipairs(footer) do
      table.insert(rows, row)
    end
    return rows
  end,
}).setup()

local delete_lines = del("NORMAL", LINEWISE)
make_sub_submaps("DELETE", del("NORMAL"), delete_lines, delete_lines, delete_lines)

-- ---------------------------------------------------------------------------
-- CHANGE
-- ---------------------------------------------------------------------------

Submap.define({
  name = "CHANGE",
  operator = true,
  escape = "NORMAL",
  back = "previous",
  catchall = "cancel",
  binds = function()
    local rows = {
      -- stylua: ignore start
      { "w",         sel_then(SEL.next_word, del("INSERT")), "Next word" },
      { "SHIFT + w", word_end_then(del("INSERT")) },
      { "e",         word_end_then(del("INSERT")), "End of next word" },
      { "SHIFT + e", word_end_then(del("INSERT")) },
      { "b",         sel_then(SEL.prev_word, del("INSERT")), "Prev word" },
      { "SHIFT + b", sel_then(SEL.prev_word, del("INSERT")) },
      { "c",         lines_then(del("INSERT", LINEWISE)), "Change line" },
      { "SHIFT + 4", sel1_then(SEL.to_eol, del("INSERT")), "End of line"   },
      { "SHIFT + 6", sel1_then(SEL.to_bol, del("INSERT")), "Start of line" },
      { "0",         zero_or(sel1_then(SEL.to_bol, del("INSERT"))), "Start of line" },
      { "SHIFT + g", to_document_edge(SEL.last_line, del("INSERT", LINEWISE)), "Last line" },
      { "i",         function() Submap.enter("CHANGE-INSIDE") end, "+Inner" },
      { "SHIFT + i", function() Submap.enter("CHANGE-INSIDE") end },
      { "a",         function() Submap.enter("CHANGE-AROUND") end, "+Around" },
      { "SHIFT + a", function() Submap.enter("CHANGE-AROUND") end },
      { "g",         function() Submap.enter("CHANGE-GOTO") end, "+Go" },
      -- stylua: ignore end
    }
    add_find_rows(rows, { key = "c", return_mode = "INSERT", apply = del("INSERT") })
    add_count_rows(rows)
    for _, row in ipairs(footer) do
      table.insert(rows, row)
    end
    return rows
  end,
}).setup()

local change_lines = del("INSERT", LINEWISE)
make_sub_submaps("CHANGE", del("INSERT"), change_lines, change_lines, change_lines)

-- ---------------------------------------------------------------------------
-- YANK
-- ---------------------------------------------------------------------------

-- collapse=false only for linewise yank, which positions the cursor itself. A find passes its own keys for that where
-- Left would not do.
local function yank(after, collapse)
  if collapse == nil then collapse = true end
  return function(command, let_go)
    reg.handle_yank("CTRL", "c", { return_mode = after, collapse = let_go or collapse }, command)
  end
end

local function yank_line(command)
  -- No Down is sent there, so nothing else would end the selection.
  local needs_collapse = Submap.is_in_explorer_field()
  yank("NORMAL", needs_collapse)(command)
  if Submap.may_edit() then send("", "DOWN") end
end

Submap.define({
  name = "YANK",
  operator = true,
  escape = "NORMAL",
  back = "previous",
  catchall = "cancel",
  binds = function()
    -- stylua: ignore start
    local rows = {
      { "w",         sel_then(SEL.next_word, yank("NORMAL")), "Next word" },
      { "e",         word_end_then(yank("NORMAL")), "Next end of word" },
      { "b",         sel_then(SEL.prev_word, yank("NORMAL")), "Prev word" },
      { "SHIFT + w", sel_then(SEL.next_word, yank("NORMAL")) },
      { "SHIFT + e", word_end_then(yank("NORMAL")) },
      { "SHIFT + b", sel_then(SEL.prev_word, yank("NORMAL")) },
      { "y",         lines_then(yank_line), "Yank line" },
      { "SHIFT + 4", sel1_then(SEL.to_eol, yank("NORMAL")), "End of line"   },
      { "0",         zero_or(sel1_then(SEL.to_bol, yank("NORMAL"))), "Start of line" },
      { "SHIFT + 6", sel1_then(SEL.to_bol, yank("NORMAL")), "Start of line" },
      { "SHIFT + g", to_document_edge(SEL.last_line, yank("NORMAL")), "Last line" },
      { "i",         function() Submap.enter("YANK-INSIDE") end, "+Inner" },
      { "SHIFT + i", function() Submap.enter("YANK-INSIDE") end },
      { "a",         function() Submap.enter("YANK-AROUND") end, "+Around" },
      { "SHIFT + a", function() Submap.enter("YANK-AROUND") end },
      { "g",         function() Submap.enter("YANK-GOTO") end, "+Go" },
      { "s",         function() Submap.enter("SURROUND") end, "+Surround" },
      -- stylua: ignore end
    }
    add_find_rows(rows, { key = "y", return_mode = "NORMAL", apply = yank("NORMAL") })
    add_count_rows(rows)
    for _, row in ipairs(footer) do
      table.insert(rows, row)
    end
    return rows
  end,
}).setup()

make_sub_submaps("YANK", yank("NORMAL"), yank("NORMAL"), yank("NORMAL"), yank("NORMAL"))

-- ---------------------------------------------------------------------------
-- SURROUND (`ys`)
-- ---------------------------------------------------------------------------

---Ask for the delimiter of the text that a motion covers. The text is selected only once the delimiter is typed, so a
---cancel leaves the cursor where it is.
---@param keys_of_motion fun(): Shortcut[]
---@return fun()
local function surround(keys_of_motion)
  return function() vim.surround.ask("motion", keys_of_motion()) end
end

---@param sel Shortcut
---@return fun(): Shortcut[]
local function repeated(sel)
  return function() return repeated_keys(sel) end
end

Submap.define({
  name = "SURROUND",
  operator = true,
  escape = "NORMAL",
  back = "YANK",
  catchall = "cancel",
  binds = function()
    local rows = {
      -- stylua: ignore start
      { "w",         surround(repeated(SEL.next_word)), "Next word" },
      { "SHIFT + w", surround(repeated(SEL.next_word)) },
      -- As `w`, because the blanks at the ends stay outside: `SEL.word_end` cuts off a letter where Ctrl+Right stops at
      -- the end of a word.
      { "e",         surround(repeated(SEL.next_word)), "Next end of word" },
      { "SHIFT + e", surround(repeated(SEL.next_word)) },
      { "s",         surround(line_keys), "Line" },
      { "SHIFT + 4", surround(function() count.clear() return { SEL.to_eol } end), "End of line" },
      { "i",         function() Submap.enter("SURROUND-INSIDE") end, "+Inner" },
      { "SHIFT + i", function() Submap.enter("SURROUND-INSIDE") end },
      { "a",         function() Submap.enter("SURROUND-AROUND") end, "+Around" },
      { "SHIFT + a", function() Submap.enter("SURROUND-AROUND") end },
      -- stylua: ignore end
    }
    add_count_rows(rows)
    -- The motion `ys0` is left out, so it cancels.
    table.insert(rows, { "0", zero_or(cancel) })
    for _, row in ipairs(footer) do
      table.insert(rows, row)
    end
    return rows
  end,
}).setup()

for _, name in ipairs({ "SURROUND-INSIDE", "SURROUND-AROUND" }) do
  Submap.define({
    name = name,
    operator = true,
    escape = "NORMAL",
    back = "SURROUND",
    catchall = "cancel",
    binds = {
      { "w", vim.surround.ask_for_word, "Word" },
      { "SHIFT + w", vim.surround.ask_for_word },
      table.unpack(footer),
    },
  }).setup()
end

CharCapture.define({
  name = vim.surround.CHAR_MODE,
  on_char = vim.surround.take,
  on_cancel = vim.surround.cancel,
  on_exit = vim.surround.on_mode_exit,
})
-- The text belongs to the window it was typed in.
Submap.registry[vim.surround.CHAR_MODE].on_other_window = "NORMAL"
