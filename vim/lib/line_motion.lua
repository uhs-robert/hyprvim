-- vim/lib/line_motion.lua
-- V-LINE mode motions with first-motion anchoring behavior, and the keys for I and A on a selection.

local VimCount = require("hyprvim.vim.lib.count") ---@class VimCount
local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap

--- @class VLineMotion
local VLineMotion = {}

---@return string
local function state_dir() return require("hyprvim.config").state_dir end

---@return string  path to the first-motion sentinel file
local function flag_path() return state_dir() .. "/vline-first-motion" end

---Return true if this is the first motion since V-LINE was entered.
---The first motion anchors the opposite end of the selection before extending.
---@return boolean
local function first_motion()
  local f = io.open(flag_path(), "r")
  if not f then return false end
  f:close()
  return true
end

local function clear_first_motion() os.remove(flag_path()) end

-- No app tells where its caret is or whether anything is selected. These say which way the caret can have left the row
-- where the selection began. They are not a count of rows: a motion at the edge of the document moves nothing, and
-- Hyprland runs a bind that sends keys a second time, on key-up.
local has_gone_down, has_gone_up = false, false
-- Whether the fixed end of the selection is at the end of its row.
local is_anchored_at_end = false
-- The `gg` or `G` that came last in this selection.
local last_edge = nil ---@type "gg"|"G"|nil

---A new selection begins, in VISUAL or V-LINE. Called when one begins and not when one ends: on key-up, after I and A
---have left the mode, they must work out the same keys again, or the app would never see those released.
---@param at_row_end? boolean  whether its fixed end is at the end of the row
function VLineMotion.begin_selection(at_row_end)
  has_gone_down, has_gone_up, is_anchored_at_end, last_edge = false, false, at_row_end == true, nil
end

---A motion that can take the caret to a later row was sent. A file explorer's text field has one row only.
function VLineMotion.note_down() has_gone_down = has_gone_down or not Submap.is_in_explorer_field() end

---A motion that can take the caret to an earlier row was sent.
function VLineMotion.note_up() has_gone_up = has_gone_up or not Submap.is_in_explorer_field() end

---Whether the first motion has set where the selection begins. Paging does not, and keeps the flag of the first
---motion.
---@return boolean
function VLineMotion.is_anchored_by_motion() return (has_gone_down or has_gone_up) and not first_motion() end

---The caret was sent to an edge of the document.
---@param key "gg"|"G"
function VLineMotion.note_document_edge(key)
  -- A repeat can be the key-up of a key that another motion has overtaken, so what was noted since stays.
  if key ~= last_edge then
    has_gone_down, has_gone_up = false, false
  end
  last_edge = key
  if key == "G" then
    VLineMotion.note_down()
  else
    VLineMotion.note_up()
  end
end

-- Home and End act on the caret's row, so they do when that is the row wanted. Otherwise Left and Right go to an edge of
-- the selection, but they leave the row if nothing is selected. A Shift key first makes sure that something is, except
-- on an empty line, where no keys are right both with and without a selection.

---Keys that let go of the selection, with the caret at the start of its first row.
---@return Shortcut[]
function VLineMotion.keys_to_first_row()
  if not has_gone_down then return { { "", "HOME" } } end
  return { { "SHIFT", has_gone_up and "END" or "RIGHT" }, { "", "LEFT" }, { "", "HOME" } }
end

---Keys that let go of the selection, with the caret at the end of its last row.
---@return Shortcut[]
function VLineMotion.keys_to_last_row()
  if not has_gone_up then return { { "", "END" } } end
  if has_gone_down then return { { "SHIFT", "HOME" }, { "", "RIGHT" }, { "", "END" } } end
  local keys = { { "SHIFT", "LEFT" }, { "", "RIGHT" } }
  -- At a soft wrap the caret can now be on the next row, and End would go to that row's end.
  if not is_anchored_at_end then keys[3] = { "", "END" } end
  return keys
end

---Let go of the selection with these keys and enter INSERT. They are sent from the bind itself, so the app gets them
---before the next letter, which would otherwise replace the selection. Writer can still take a letter right behind them
---first, as it does behind an arrow key that is typed.
---@param mode "VISUAL"|"V-LINE"  the mode of the bind
---@param keys Shortcut[]
function VLineMotion.insert_after(mode, keys)
  Hypr.send_all(keys)
  -- On key-up Hyprland runs the bind once more, and an Escape typed in between has gone to NORMAL by then.
  if Submap.current ~= mode then return end
  VimCount.clear()
  Submap.enter("INSERT")
end

---V-LINE begins on the line of the caret. Sets the first-motion flag so the next `j`/`k` anchors correctly.
function VLineMotion.setup()
  local f = io.open(flag_path(), "w")
  if f then f:close() end
  VLineMotion.begin_selection(true)
end

---Clear the first-motion flag. Called on V-LINE exit to avoid stale state.
function VLineMotion.reset() clear_first_motion() end

---Extend the V-LINE selection downward by `n` lines.
---On first motion, anchors the top of the selection at the start of the current line.
---@param n integer|nil  defaults to current count
function VLineMotion.down(n)
  n = n or VimCount.get()
  local cmds = {}
  if first_motion() then
    cmds[#cmds + 1] = { "", "HOME" }
    cmds[#cmds + 1] = { "SHIFT", "END" }
    is_anchored_at_end = false
    clear_first_motion()
  end
  VLineMotion.note_down()
  for _ = 1, n do
    cmds[#cmds + 1] = { "SHIFT", "DOWN" }
  end
  cmds[#cmds + 1] = { "SHIFT", "END" }
  Hypr.send_all(cmds)
end

---Extend the V-LINE selection upward by `n` lines.
---On first motion, anchors the bottom of the selection at the end of the current line.
---@param n integer|nil
function VLineMotion.up(n)
  n = n or VimCount.get()
  local cmds = {}
  if first_motion() then
    cmds[#cmds + 1] = { "", "END" }
    cmds[#cmds + 1] = { "SHIFT", "HOME" }
    is_anchored_at_end = true
    clear_first_motion()
  end
  VLineMotion.note_up()
  for _ = 1, n do
    cmds[#cmds + 1] = { "SHIFT", "UP" }
  end
  cmds[#cmds + 1] = { "SHIFT", "HOME" }
  Hypr.send_all(cmds)
end

---Extend the V-LINE selection up by `n` paragraphs (`{`).
---@param n integer|nil
function VLineMotion.paragraph_up(n)
  n = n or VimCount.get()
  if first_motion() then
    Hypr.send_all({ { "", "END" }, { "SHIFT", "HOME" } })
    clear_first_motion()
  end
  VLineMotion.note_up()
  for _ = 1, n do
    Hypr.send("CTRL SHIFT", "UP")
  end
end

---Extend the V-LINE selection down by `n` paragraphs (`}`).
---@param n integer|nil
function VLineMotion.paragraph_down(n)
  n = n or VimCount.get()
  if first_motion() then
    Hypr.send("", "END")
    clear_first_motion()
  end
  VLineMotion.note_down()
  for _ = 1, n do
    Hypr.send("CTRL SHIFT", "DOWN")
  end
end

---Extend the V-LINE selection to the document start (`gg`).
function VLineMotion.goto_start()
  if first_motion() then
    Hypr.send("", "END")
    is_anchored_at_end = true
    clear_first_motion()
  end
  VLineMotion.note_document_edge("gg")
  Hypr.send("CTRL SHIFT", "HOME")
end

---Extend the V-LINE selection to the document end (`G`).
function VLineMotion.goto_end()
  if first_motion() then
    Hypr.send("", "HOME")
    is_anchored_at_end = false
    clear_first_motion()
  end
  VLineMotion.note_document_edge("G")
  Hypr.send("CTRL SHIFT", "END")
end

return VLineMotion
