-- vim/features/visual.lua
-- Edits of a selection that need its text first.

local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local Callback = require("hyprvim.lib.callback") ---@class Callback
local Clipboard = require("hyprvim.lib.clipboard") ---@class Clipboard
local Registers = require("hyprvim.vim.features.registers") ---@class Registers
local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local Utils = require("hyprvim.lib.utils") ---@class HyprVimUtils
local VimCount = require("hyprvim.vim.lib.count") ---@class VimCount
local shortcuts = require("hyprvim.vim.lib.motion.shortcuts")

--- @class VisualEdit
local Visual = {}

local SEL = shortcuts.SELECT
local UP, HOME, END = { "", "UP" }, { "", "HOME" }, { "", "END" }

---Mode that holds the keys while an edit waits for the app. They would change the selection.
Visual.WAIT_MODE = "V-WAIT"

local COPY_TIMEOUT_S = 0.3
-- For a hyprctl that never calls back.
local ANSWER_TIMEOUT_MS = 1500
-- An app needs this long for each of many selecting keys, so the text of the cut is late on the clipboard.
local MANY_KEYS, MS_PER_KEY = 50, 4

---Copy the selection and wait until its text is on the clipboard. An app that copies nothing within the time limit gives "".
---@param window string  selector of the window to copy in
---@param may_copy fun(): boolean  asked right before the copy key is sent
---@param cb fun(text: string, previous: string)  previous: what was on the clipboard, which the copy replaces
function Visual.copy_selection(window, may_copy, cb)
  local text_path, previous_path = Utils.tmp_path("selection"), Utils.tmp_path("clip")
  local function take(path)
    local file = io.open(path, "r")
    local content = file and file:read("*a") or ""
    if file then file:close() end
    os.remove(path)
    return content
  end

  local is_over = false
  local function finish()
    if is_over then return end
    is_over = true
    cb(take(text_path), take(previous_path))
  end

  local copy = Callback.register(function()
    if not is_over and may_copy() then Hypr.send("CTRL", "c", window) end
  end)
  local wait_for_text = [[while ! [ -s "$0" ]; do wl-paste --no-newline >"$0" 2>/dev/null || sleep 0.005; done]]
  Hypr.exec(table.concat({
    string.format("timeout %s wl-paste --no-newline 2>/dev/null >%s", COPY_TIMEOUT_S, Utils.sh_escape(previous_path)),
    -- or the older text would be taken for the copy
    "wl-copy --clear",
    "hyprctl eval " .. Utils.sh_escape(copy),
    string.format("timeout %s sh -c %s %s", COPY_TIMEOUT_S, Utils.sh_escape(wait_for_text), Utils.sh_escape(text_path)),
    "hyprctl eval " .. Utils.sh_escape((Callback.register(finish))),
  }, "; "))
  hl.timer(finish, { timeout = ANSWER_TIMEOUT_MS, type = "oneshot" })
end

-- UTF-8 lead bytes of Hebrew, Arabic and other scripts written from right to left.
local RIGHT_TO_LEFT = "[\xD6-\xDF]"

---Which end of a selection the caret is at, from its text before and after one more Shift+Left. Apps do not tell, and
---in LibreOffice a plain Left does not go to the start of the selection.
---@param text string  more than one character, and not all the same
---@param text_after string
---@return "start"|"end"|nil  nil when the text was no selection: some editors copy the line when nothing is selected
local function caret_end(text, text_after)
  local shorter, longer = text_after, text
  if #shorter > #longer then
    shorter, longer = longer, shorter
  end
  -- Also when nothing changed, at the start of the document.
  if longer:sub(-#shorter) == shorter then return "start" end
  return longer:sub(1, #shorter) == shorter and "end" or nil
end

---Keys that select every line of a selection of several lines, from the first one down. Shift+Up from the last one would
---stop at the top of a page in Writer.
---@param text string  the selected text
---@param caret "start"|"end"
---@return Shortcut[]
local function keys_to_whole_lines(text, caret)
  -- GTK takes Home from the start of the selection and End from its end, other apps take both from the caret.
  local keys = caret == "end" and { END, HOME } or { HOME }
  local function add(key, times)
    for _ = 1, times do
      keys[#keys + 1] = key
    end
  end
  local _, breaks = text:gsub("\n", "")
  if caret == "end" then add(UP, breaks) end
  -- A break at the end leads to a line of which nothing is selected.
  local ends_at_break = text:sub(-1) == "\n"
  add(shortcuts.VISUAL.j, ends_at_break and breaks - 1 or breaks)
  add(SEL.to_eol, 1)
  return keys
end

---@param command? HyprVimPendingCommand
local function cut_lines(command) Registers.handle_delete("NORMAL", command, nil, { linewise = true }) end

---Delete every line that the selection touches, as `D` and `X` do. Not for a terminal: Ctrl+C stops the program in it.
---Deletes nothing when the app copies nothing, since the lines are then unknown.
function Visual.delete_lines()
  VimCount.clear()
  -- One line, and no Down may be sent there.
  if Submap.is_in_explorer_field() then return Hypr.send_burst(SEL.line_from_end, cut_lines) end

  local active = hl.get_active_window()
  if not active then return end
  local address, window = active.address, "address:" .. active.address
  local users_clipboard = Utils.read_head(Clipboard.pre_vim_path())
  Submap.enter(Visual.WAIT_MODE)

  ---@return boolean
  local function may_go_on()
    local focused = hl.get_active_window()
    local is_waiting = Submap.current == Visual.WAIT_MODE and Submap.active() == Visual.WAIT_MODE
    return is_waiting and focused ~= nil and focused.address == address and Submap.may_edit()
  end

  ---@param previous string  see `copy_selection`
  local function give_up(previous)
    -- The exit from vim mode gives the user's clipboard back, and the copy can have come after that.
    local wanted = Submap.current == "reset" and users_clipboard or previous
    if wanted ~= "" then Clipboard.write(wanted) end
    if Submap.current ~= Visual.WAIT_MODE then return end
    Hypr.send_burst(SEL.deselect)
    Hypr.normal()
  end

  ---@param keys Shortcut[]
  ---@param previous string
  local function cut(keys, previous)
    local function select_and_cut()
      if not may_go_on() then return give_up(previous) end
      local is_slow = #keys > MANY_KEYS
      local command = Hypr.begin_command(is_slow and #keys * MS_PER_KEY or 0)
      for _, key in ipairs(keys) do
        Hypr.send(key[1], key[2], window)
      end
      local is_cut = false
      -- With `"_` the delete first reads the clipboard, and asks this command again before it cuts.
      cut_lines(setmetatable({
        is_in_window = function() return command.is_in_window() and (is_cut or may_go_on()) end,
        drop = function() give_up(previous) end,
        finish = function(mode)
          is_cut = true
          command.finish(mode)
        end,
      }, { __index = command }))
    end
    -- `"_` keeps what is on the clipboard, and that must not be the copy.
    if Registers.get_pending() ~= "_" or previous == "" then return select_and_cut() end
    Clipboard.write(previous, nil, select_and_cut)
  end

  -- The copy would hide the last cut from its register.
  Registers.settle(function()
    if not may_go_on() then return give_up("") end
    Visual.copy_selection(window, may_go_on, function(text, previous)
      -- Nothing in empty lines can be cut.
      local has_text = text:find("[^\n]") ~= nil
      if not has_text or not may_go_on() then return give_up(previous) end
      if not text:find("\n", 1, true) then return cut(SEL.line_from_end, previous) end
      -- On such a line Home and End go to the wrong end of the selection in GTK, and so to other lines.
      if text:find(RIGHT_TO_LEFT) then return give_up(previous) end

      Hypr.send(SEL.prev_char[1], SEL.prev_char[2], window)
      Visual.copy_selection(window, may_go_on, function(text_after)
        if text_after ~= text then Hypr.send(SEL.next_char[1], SEL.next_char[2], window) end
        local caret = text_after ~= "" and caret_end(text, text_after)
        if not caret or not may_go_on() then return give_up(previous) end
        cut(keys_to_whole_lines(text, caret), previous)
      end)
    end)
  end)
end

return Visual
