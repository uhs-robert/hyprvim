-- keys/submaps/modes/visual.lua
-- VISUAL, V-I, V-A submaps

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local vim = require("hyprvim.vim") ---@class Vim
local motion = vim.motion
local lm = vim.line_motion
local count = vim.count
local reg = vim.registers
local wk = require("hyprvim.whichkey") ---@class WhichKey
local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local Window = require("hyprvim.hypr.window") ---@class HyprVimWindow
local VisualEdit = require("hyprvim.vim.features.visual") ---@class VisualEdit
local common = require("hyprvim.keys.submaps.common")
local LEADER = common.keys()

local send = Hypr.send

local normal = Submap.switch("NORMAL")
local va = motion.action_visual
local vm = motion.action
local va_seq = motion.action_selection
local VS = motion.shortcuts.VISUAL
local SEL = motion.shortcuts.SELECT

-- ── Visual actions ────────────────────────────────────────────────────────────
local function whole_lines()
  Hypr.send_burst({}, function(command)
    -- An `I` or `A` typed right behind has entered INSERT, where the next letter would replace the lines.
    if not command.is_current() then return end
    Hypr.send_all({ { "SHIFT", "HOME" }, { "SHIFT", "END" } })
    command.finish("V-LINE")
    local is_escaped = command.end_mode ~= nil
    if is_escaped then motion.send_sequence(SEL.deselect) end
  end)
end

local function yank_line()
  Hypr.send_burst({}, function(command)
    -- An `I` or `A` typed right behind has entered INSERT, where the next letter would replace the line.
    if reg.is_selection_released() then return reg.clear_pending() end
    Hypr.send_all(SEL.line_from_end)
    reg.handle_yank("CTRL", "c", { collapse = true }, command)
  end)
end

-- stylua: ignore start
local function change_sel()    reg.handle_delete("INSERT") end
local function delete_sel()    reg.handle_delete("NORMAL") end
local function yank_sel()      reg.handle_yank("CTRL", "c", { collapse = true }) end
local function paste_sel()     reg.handle_paste("CTRL", "v", "NORMAL", count.get(), not Window.is_terminal()) end
local function sel_bol()       motion.send_raw(VS.H) end
local function sel_eol()       motion.send_raw(VS.L) end
local function sel_page_down() motion.send_raw(VS["CTRL + e"]) end
local function sel_page_up()   motion.send_raw(VS["CTRL + y"]) end
local function sel_last_line() motion.goto_line("G", true) end

---Return an action that passes a CTRL+key shortcut through without leaving visual mode.
---@param key string
---@return fun()
local function fmt(key) return function() send("CTRL", key) end end

---Return an action that passes a CTRL+key shortcut and returns to normal mode.
---@param key string
---@return fun()
local function passthrough(key) return function() Hypr.tap("CTRL", key) normal() end end
-- stylua: ignore end

---Return an action that deletes the lines of the selection, or runs `in_terminal`, where the copy key would stop the program.
---@param in_terminal fun()
---@return fun()
local function delete_lines_or(in_terminal)
  return function()
    wk.close()
    if Window.is_terminal() then return in_terminal() end
    VisualEdit.delete_lines()
  end
end
local delete_lines = delete_lines_or(function()
  Hypr.tap(VS.H[1], VS.H[2])
  Hypr.tap("", "Delete")
  normal()
end)

-- Whether a key other than a digit was typed since `v`. Without one nothing is selected, unless the mouse did it. A menu
-- that was opened and cancelled does not count.
local has_moved = false

---Return a bind row that notes its key as typed.
---@param row table
---@return table
local function noting_move(row)
  local action = row[2]
  return {
    row[1],
    function()
      has_moved = true
      return action()
    end,
    row[3],
    row[4],
  }
end

---Return an action for a motion that can take the caret to a later row.
---@param action fun()
---@return fun()
local function down(action)
  return function()
    lm.note_down()
    return action()
  end
end

---Return an action for a motion that can take the caret to an earlier row.
---@param action fun()
---@return fun()
local function up(action)
  return function()
    lm.note_up()
    return action()
  end
end

---`I`: insert at the start of the first selected row.
local function insert_at_start()
  -- The mouse can have selected something before `v`. Left goes to its start, and Right back when nothing was selected.
  if not has_moved then return lm.insert_after("VISUAL", { { "", "LEFT" }, { "", "RIGHT" }, { "", "HOME" } }) end
  lm.insert_after("VISUAL", lm.keys_to_first_row())
end

---`A`: insert behind the selection.
local function append_at_end() lm.insert_after("VISUAL", { { "", "RIGHT" } }) end

---Paste over the selection and save the text that goes. In a terminal it only pastes.
local function paste_and_save()
  wk.close()
  if Window.is_terminal() then return paste_sel() end
  VisualEdit.paste_over({}, has_moved)
end

-- Modes that VISUAL comes back from with the selection it had.
local KEEPS_SELECTION = { ["G-VISUAL"] = true, ["V-INSIDE"] = true, ["V-AROUND"] = true, ["V-LINE"] = true }

local footer = common.footer()

-- ---------------------------------------------------------------------------
-- VISUAL
-- ---------------------------------------------------------------------------

Submap.define({
  name = "VISUAL",
  sticky = true,
  on_enter = function(ctx)
    count.clear()
    if not ctx.is_cancelled then has_moved = ctx.from ~= "NORMAL" end
    if not KEEPS_SELECTION[ctx.from] then lm.begin_selection() end
  end,
  escape = function()
    motion.send_sequence(SEL.deselect)
    normal()
  end,
  back = function()
    wk.close()
    normal()
  end,
  catchall = "stay",
  binds = function()
    local rows = {
      -- stylua: ignore start
      -- Count
      { "0", count.handle_zero_visual, "Start of line" },
      -- Mode switches
      { "g", Submap.switch("G-VISUAL"), "+Goto" },
      { "SHIFT + v", whole_lines, "V-Line mode" },
      -- Editor
      { LEADER .. " + n", vim.editor.open_from_submap(),                  "Edit in Vim (Normal)" },
      { LEADER .. " + i", vim.editor.open_from_submap({ insert = true }), "Edit in Vim (Insert)" },
      -- Char motions
      { "h",           up(va("h")),    "Left",              { repeating = true } },
      { "j",           down(va("j")),  "Down",              { repeating = true } },
      { "k",           up(va("k")),    "Up",                { repeating = true } },
      { "l",           down(va("l")),  "Right",             { repeating = true } },
      { "SHIFT + h",   va("H"),        "Start of line",     { repeating = true } },
      { "SHIFT + j",   down(va("J")),  "Down a paragraph",  { repeating = true } },
      { "SHIFT + k",   up(va("K")),    "Up a paragraph",    { repeating = true } },
      { "SHIFT + l",   va("L"),        "End of line",       { repeating = true } },
      -- Word
      { "b",           up(va("b")),    "Prev word",         { repeating = true } },
      { "e",           down(va("e")),  "Next end word",     { repeating = true } },
      { "w",           down(va("w")),  "Next word",         { repeating = true } },
      { "SHIFT + b",   up(va("B")),    "Prev WORD",         { repeating = true } },
      { "SHIFT + e",   down(va("E")),  "Next end of WORD",  { repeating = true } },
      { "SHIFT + w",   down(va("W")),  "Next WORD",         { repeating = true } },
      -- Paragraph
      { "SHIFT + BRACKETLEFT",  up(va_seq({ { "SHIFT", "HOME" }, { "CTRL SHIFT", "UP" } })),     "Paragraph start", { repeating = true } },
      { "SHIFT + BRACKETRIGHT", down(va_seq({ { "SHIFT", "END" },  { "CTRL SHIFT", "DOWN" } })), "Paragraph end",   { repeating = true } },
      -- Line / page
      { "SHIFT + MINUS", sel_bol,              "Start of line", { repeating = true } },
      { "SHIFT + 4",     sel_eol,              "End of line",   { repeating = true } },
      { "CTRL + e",      down(sel_page_down),  "Page down",     { repeating = true } },
      { "CTRL + y",      up(sel_page_up),      "Page up",       { repeating = true } },
      -- No repeat: after a counted `G`, the held key would go on to the end of the document.
      { "SHIFT + g",     sel_last_line,        "Last line" },
      -- Undo
      { "u",        vm("u"),        "Undo", { repeating = true } },
      { "SHIFT + u", vm("u"),       "Undo", { repeating = true } },
      { "CTRL + r",  vm("CTRL + r"), "Redo", { repeating = true } },
      -- Change / delete / yank / paste
      { "c",         change_sel,    "Change"                                  },
      { "SHIFT + x", delete_lines_or(delete_sel), "Delete lines"              },
      { "x",         delete_sel,    "Delete",     { repeating = true }        },
      { "d",         delete_sel,    "Delete",     { repeating = true }        },
      { "SHIFT + d", delete_lines,  "Delete lines"                            },
      { "y",         yank_sel,      "Yank"                                    },
      { "SHIFT + y", yank_line,     "Yank to line start"                      },
      { "p",         paste_and_save, "Paste"                                  },
      { "SHIFT + p", paste_sel,     "Paste, keep registers", { repeating = true } },
      { "SHIFT + s", vim.surround.ask_for_selection, "Surround"               },
      -- Normal shortcuts passthrough
      { "CTRL + x", passthrough("x"), "Cut",       { repeating = true } },
      { "CTRL + p", passthrough("v"), "Paste",     { repeating = true } },
      { "CTRL + v", passthrough("v"), "Paste",     { repeating = true } },
      { "CTRL + b", fmt("b"),         "Bold",      { repeating = true } },
      { "CTRL + i", fmt("i"),         "Italic",    { repeating = true } },
      { "CTRL + u", fmt("u"),         "Underline", { repeating = true } },
      { "CTRL + s", fmt("s"),         "Save",      { repeating = true } },
      -- Sub-submaps
      { "i",         Submap.switch("V-INSIDE"), "+Inner"  },
      { "a",         Submap.switch("V-AROUND"), "+Around" },
      { "SHIFT + i", insert_at_start, "Insert at start of line" },
      { "SHIFT + a", append_at_end,   "Insert after selection" },
      -- stylua: ignore end
    }
    -- `p` and `I` ask whether there was a move. `g`, `i` and `a` only open a menu, which can be cancelled.
    local is_no_move = { p = true, ["SHIFT + i"] = true, g = true, i = true, a = true }
    for i, row in ipairs(rows) do
      if not is_no_move[row[1]] then rows[i] = noting_move(row) end
    end
    for i = 1, 9 do
      table.insert(rows, { tostring(i), function() count.append(tostring(i)) end })
    end
    for _, row in ipairs(footer) do
      table.insert(rows, row)
    end
    return rows
  end,
}).setup()

-- ---------------------------------------------------------------------------
-- V-INSIDE / V-AROUND (text objects in visual mode)
-- ---------------------------------------------------------------------------

---@param name        string   submap name
---@param parent_name string   submap to return to, with the object selected or the old selection kept
---@param objects     { [1]: string, [2]: Shortcut[], [3]: string, [4]: Shortcut }[]  { key, seq, label, ext }
local function visual_text_object(name, parent_name, objects)
  local parent = Submap.switch(parent_name)
  local binds = { table.unpack(footer) }
  for _, obj in ipairs(objects) do
    local key, seq, label, ext = obj[1], obj[2], obj[3], obj[4]
    local act = function()
      -- The object begins a selection of its own, forward.
      lm.begin_selection()
      lm.note_down()
      -- All in one callback: keys sent from the bind would go ahead of the object, and Hyprland would run the bind once
      -- more on key-up, when an `I` or `A` may have entered INSERT.
      motion.send_selection(motion.object_keys(seq, ext))
      parent()
    end
    table.insert(binds, { key, act, label })
    table.insert(binds, { "SHIFT + " .. key, act })
  end
  Submap.define({
    name = name,
    escape = parent_name,
    back = "previous",
    catchall = "cancel",
    binds = binds,
  }).setup()
end

-- Around objects reuse the inner recipes, matching the operator submaps.
visual_text_object("V-INSIDE", "VISUAL", {
  { "w", SEL.inner_word, "Word", SEL.next_word },
  { "p", SEL.inner_para, "Paragraph", SEL.next_para },
})

visual_text_object("V-AROUND", "VISUAL", {
  { "w", SEL.inner_word, "Word", SEL.next_word },
  { "p", SEL.inner_para, "Paragraph", SEL.next_para },
})

-- ---------------------------------------------------------------------------
-- V-WAIT (an edit of the selection is under way)
-- ---------------------------------------------------------------------------

Submap.define({
  name = reg.WAIT_MODE,
  operator = true,
  escape = function()
    if not Hypr.escape_held_command() then normal() end
  end,
  -- The edit belongs to the window it was typed in.
  on_other_window = "NORMAL",
  on_exit = VisualEdit.on_wait_exit,
  catchall = "stay",
  binds = common.exit_rows(),
}).setup()
