-- keys/submaps/modes/v-line.lua
-- V-LINE, G-VLINE submaps

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local vim = require("hyprvim.vim") ---@class Vim
local motion = vim.motion
local count = vim.count
local lm = vim.line_motion
local reg = vim.registers
local wk = require("hyprvim.whichkey") ---@class WhichKey
local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local Window = require("hyprvim.hypr.window") ---@class HyprVimWindow
local VisualEdit = require("hyprvim.vim.features.visual") ---@class VisualEdit
local common = require("hyprvim.keys.submaps.common")

local LEADER = common.keys()

local send = Hypr.send
local VS = motion.shortcuts.VISUAL
local SEL = motion.shortcuts.SELECT
local function normal() Submap.enter("NORMAL") end
local function vline() Submap.enter("V-LINE") end

---Return an action for a bind of `mode` that sends keys and then goes to `next_mode`. On key-up Hyprland runs such a bind
---once more, and an `I` or `A` typed in between has entered INSERT by then.
---@param mode string
---@param next_mode string
---@param action fun()
---@return fun()
local function then_enter(mode, next_mode, action)
  return function()
    local is_key_up = Submap.current ~= mode
    action()
    if not is_key_up then Submap.enter(next_mode) end
  end
end

local function cut_lines(return_mode) reg.handle_delete(return_mode, nil, nil, { linewise = true }) end
local function delete_lines()
  lm.reset()
  if not Window.is_terminal() then return cut_lines("NORMAL") end
  Hypr.tap(VS.H[1], VS.H[2])
  Hypr.tap("", "Delete")
  normal()
end
local function paste_lines()
  lm.reset()
  reg.handle_paste("CTRL", "v", "NORMAL", count.get(), not Window.is_terminal())
end
---Paste over the lines and save the text that goes. In a terminal it only pastes.
local function paste_and_save()
  wk.close()
  if Window.is_terminal() then return paste_lines() end
  lm.reset()
  VisualEdit.paste_over({ linewise = true }, true)
end

---Return an action for `gg` and `G`. With a count they would mean line N, which can be above or below the selection,
---so the count cancels the command.
---@param extend fun()
---@return fun()
local function to_document_edge(extend)
  return function()
    if count.peek() == "" then
      extend()
    else
      count.clear()
      reg.clear_pending()
    end
  end
end

---Return an action that lets go of the selection and enters INSERT.
---@param keys_of fun(): Shortcut[]
---@return fun()
local function insert_at(keys_of)
  return function()
    lm.reset()
    lm.insert_after("V-LINE", keys_of())
  end
end

---Return an action that extends the selection by a page.
---@param key "CTRL + e"|"CTRL + y"
---@param note fun()
---@return fun()
local function page(key, note)
  return function()
    note()
    motion.send_raw(VS[key])
  end
end

local function surround_lines()
  lm.reset()
  vim.surround.ask_for_lines()
end

---Return an action that extends the selection by [count] lines or paragraphs. Does nothing in a file explorer's text
---field: no Up or Down is sent there, and the Home and End around them would undo the selection.
---@param extend fun(n: integer)
---@return fun()
local function by_count(extend)
  return function()
    local n = count.get()
    if not Submap.is_in_explorer_field() then extend(n) end
  end
end

local footer = common.footer()

-- ---------------------------------------------------------------------------
-- V-LINE
-- ---------------------------------------------------------------------------

Submap.define({
  name = "V-LINE",
  sticky = true,
  on_enter = function(ctx)
    if ctx.from == "G-VLINE" then return end -- keep the line-selection anchor on return from G-VLINE
    count.clear()
    -- From VISUAL, which has selected the lines. In between it can have waited for the clipboard.
    if ctx.from == "VISUAL" or ctx.from == reg.WAIT_MODE then
      lm.reset()
      return
    end
    lm.setup()
    -- The first motion sets the start of the selection itself. Behind it these keys would leave only the line it went to.
    motion.send_selection(SEL.line_from_end, lm.is_anchored_by_motion)
  end,
  escape = function()
    lm.reset()
    motion.send_sequence(SEL.deselect)
    normal()
  end,
  back = "escape",
  catchall = "stay",
  binds = function()
    local rows = {
      -- stylua: ignore start
      -- Editor
      { LEADER .. " + n", vim.editor.open_from_submap(),                  "Edit in Vim (Normal)" },
      { LEADER .. " + i", vim.editor.open_from_submap({ insert = true }), "Edit in Vim (Insert)" },
      -- Mode switches
      { "v", then_enter("V-LINE", "VISUAL", function() lm.reset() send("SHIFT", "HOME") end), "Visual mode" },
      -- Motions
      { "j",                    by_count(lm.down),           "Down",           { repeating = true } },
      { "k",                    by_count(lm.up),             "Up",             { repeating = true } },
      { "SHIFT + BRACKETLEFT",  by_count(lm.paragraph_up),   "Prev paragraph" },
      { "SHIFT + BRACKETRIGHT", by_count(lm.paragraph_down), "Next paragraph" },
      { "CTRL + e",             page("CTRL + e", lm.note_down), "Page down", { repeating = true } },
      { "CTRL + y",             page("CTRL + y", lm.note_up),   "Page up",   { repeating = true } },
      { "SHIFT + g",            to_document_edge(lm.goto_end), "Last line" },
      -- Undo
      { "u",       function() motion.send("u") end,          "Undo", { repeating = true } },
      { "CTRL + r", function() motion.send("CTRL + r") end,  "Redo", { repeating = true } },
      -- Insert
      { "SHIFT + i", insert_at(lm.keys_to_first_row), "Insert at start of line" },
      { "SHIFT + a", insert_at(lm.keys_to_last_row),  "Insert at end of line" },
      -- Change / delete / yank / paste
      { "c",         function() lm.reset() cut_lines("INSERT") end, "Change" },
      { "SHIFT + x", function() wk.close() lm.reset() cut_lines("NORMAL") end, "Delete lines", { repeating = true } },
      { "x",         function() lm.reset() cut_lines("NORMAL") end, "Delete", { repeating = true } },
      { "d",         function() lm.reset() cut_lines("NORMAL") end, "Delete", { repeating = true } },
      { "SHIFT + d", delete_lines, "Delete" },
      { "y",         function() lm.reset() reg.handle_yank("CTRL", "c", { collapse = true }) end, "Yank", { repeating = true } },
      { "p",         paste_and_save, "Paste" },
      { "SHIFT + p", paste_lines, "Paste, keep registers", { repeating = true } },
      { "SHIFT + s", surround_lines, "Surround" },
      -- Normal shortcuts passthrough
      { "CTRL + x", function() Hypr.tap("CTRL", "x") normal() end, "Cut", { repeating = true } },
      { "CTRL + p", function() Hypr.tap("CTRL", "v") normal() end, "Paste", { repeating = true } },
      { "CTRL + v", function() Hypr.tap("CTRL", "v") normal() end, "Paste", { repeating = true } },
      { "CTRL + b", function() send("CTRL", "b") end, "Bold", { repeating = true } },
      { "CTRL + i", function() send("CTRL", "i") end, "Italic", { repeating = true } },
      { "CTRL + u", function() send("CTRL", "u") end, "Underline", { repeating = true } },
      { "CTRL + s", function() send("CTRL", "s") end, "Save", { repeating = true } },
      -- G-VLINE
      { "g",         Submap.switch("G-VLINE"), "+Go Line" },
      -- stylua: ignore end
    }
    for i = 0, 9 do
      table.insert(rows, { tostring(i), function() count.append(tostring(i)) end })
    end
    for _, row in ipairs(footer) do
      table.insert(rows, row)
    end
    return rows
  end,
}).setup()

-- ---------------------------------------------------------------------------
-- G-VLINE
-- ---------------------------------------------------------------------------

Submap.define({
  name = "G-VLINE",
  escape = function()
    count.clear()
    reg.clear_pending()
    vline()
  end,
  back = "previous",
  catchall = "stay",
  binds = function()
    local rows = {
    -- stylua: ignore start
    { "g",         then_enter("G-VLINE", "V-LINE", to_document_edge(lm.goto_start)), "First line" },
    { "SHIFT + g", then_enter("G-VLINE", "V-LINE", to_document_edge(lm.goto_end)),   "Last line"  },
    { "s",         surround_lines, "Surround" },
    { "n",         vim.editor.open_from_submap(),                  "Edit in Vim (Normal)" },
    { "i",         vim.editor.open_from_submap({ insert = true }), "Edit in Vim (Insert)" },
      -- stylua: ignore end
    }
    for _, row in ipairs(footer) do
      table.insert(rows, row)
    end
    return rows
  end,
}).setup()
