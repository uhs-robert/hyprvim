-- vim/features/visual.lua
-- Edits of a selection that need its text first.

local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local Callback = require("hyprvim.lib.callback") ---@class Callback
local Clipboard = require("hyprvim.lib.clipboard") ---@class Clipboard
local FindChar = require("hyprvim.vim.features.find_char") ---@class FindChar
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
-- An app needs this long for each of many selecting keys.
local MS_PER_KEY = 4

---Read a file and remove it.
---@param path string
---@return string|nil  nil when there is none
local function take_file(path)
  local file = io.open(path, "r")
  if not file then return nil end
  local content = file:read("*a")
  file:close()
  os.remove(path)
  return content
end

--- @class CopyOptions
--- @field previous_path? string  file that gets what is on the clipboard, which the copy replaces. If that cannot be read within the time limit, there is no file and nothing is copied
--- @field extra_ms? integer  more time for the app

---Copy the selection and wait until its text is on the clipboard.
---@param window string  selector of the window to copy in
---@param may_copy fun(): boolean  asked right before the copy key is sent
---@param cb fun(text: string|nil)  nil when the app has not handed over all of a text within the time limit
---@param opts? CopyOptions
function Visual.copy_selection(window, may_copy, cb, opts)
  opts = opts or {}
  local extra_ms = opts.extra_ms or 0
  local text_path = Utils.tmp_path("selection")
  local is_over = false
  local function finish()
    if is_over then return end
    is_over = true
    cb(take_file(text_path))
  end

  local copy = Callback.register(function()
    if not is_over and may_copy() then Hypr.send("CTRL", "c", window) end
  end)
  -- The time limit can stop wl-paste halfway, so the file gets its name only once it is whole. The first name has no
  -- extension, because wl-paste asks the app for the type that goes with it.
  local wait_for_text =
    [[until wl-paste --no-newline >"$0-part" 2>/dev/null && [ -s "$0-part" ] && mv "$0-part" "$0"; do sleep 0.005; done]]
  local command = table.concat({
    -- or the older text would be taken for the copy
    "wl-copy --clear",
    "hyprctl eval " .. Utils.sh_escape(copy),
    string.format(
      "timeout %s sh -c %s %s",
      COPY_TIMEOUT_S + extra_ms / 1000,
      Utils.sh_escape(wait_for_text),
      Utils.sh_escape(text_path)
    ),
    "rm -f " .. Utils.sh_escape(text_path .. "-part"),
  }, "; ")
  if opts.previous_path then
    local path = Utils.sh_escape(opts.previous_path)
    local save = string.format("timeout %s wl-paste --no-newline 2>/dev/null >%s", COPY_TIMEOUT_S, path)
    -- 124: timeout has stopped it. An empty clipboard is an error of another number.
    command = string.format("%s; if [ $? -eq 124 ]; then rm -f %s; else %s; fi", save, path, command)
  end
  Hypr.exec(command .. "; hyprctl eval " .. Utils.sh_escape((Callback.register(finish))))
  hl.timer(finish, { timeout = ANSWER_TIMEOUT_MS + extra_ms, type = "oneshot" })
end

-- Some editors copy the line when nothing is selected. If the text is no longer than this and could be such a line,
-- `find_caret` cannot tell the two cases apart.
local MAX_UNSURE_STEPS = 2

---@param text string
---@return boolean
local function is_too_short_to_tell(text)
  -- Long text is not split up: this runs in the compositor.
  return #text < 100 and #FindChar.caret_steps(text) <= MAX_UNSURE_STEPS
end

-- UTF-8 lead bytes of Hebrew, Arabic and other scripts written from right to left.
local RIGHT_TO_LEFT = "[\xD6-\xDF]"

---@param longer  string
---@param shorter string
---@return "first"|"last"|nil  which caret step of the longer text the shorter one lacks; nil when that is not the only difference
local function missing_step(longer, shorter)
  local function is_one_step(rest) return #FindChar.caret_steps(rest) == 1 end
  local extra = #longer - #shorter
  if extra <= 0 then return nil end
  if longer:sub(1, #shorter) == shorter and is_one_step(longer:sub(-extra)) then return "last" end
  return longer:sub(extra + 1) == shorter and is_one_step(longer:sub(1, extra)) and "first" or nil
end

---Keys that select every line of a selection of several lines, from the first one down. Shift+Up from the last one would
---stop at the top of a page in Writer.
---@param breaks integer  between those lines
---@param caret "start"|"end"
---@param ends_at_break boolean  the selection goes on to the start of the next line
---@return Shortcut[]
local function keys_to_whole_lines(breaks, caret, ends_at_break)
  -- GTK takes Home from the start of the selection and End from its end, other apps take both from the caret.
  local keys = caret == "end" and { END, HOME } or { HOME }
  local function add(key, times)
    for _ = 1, times do
      keys[#keys + 1] = key
    end
  end
  if caret == "end" then add(UP, ends_at_break and breaks + 1 or breaks) end
  add(shortcuts.VISUAL.j, breaks)
  add(SEL.to_eol, 1)
  return keys
end

---@param text string
---@return integer
local function count_breaks(text) return select(2, text:gsub("\n", "")) end

---A `D` or `X` on its way.
---@class LineDelete
---@field address string  of the window it was typed in
---@field window  string  selector of that window

---The one that holds the keys. Once its mode has ended it is cancelled for good, also when a newer one holds them again.
---@type LineDelete|nil
local running
---The one that uses the clipboard, which can still be a cancelled one.
---@type LineDelete|nil
local unfinished
---@type fun()|nil starts the one that waits for it
local start_waiting

---Called when the wait mode ends. Lets go of the text at once: any later, the user can have selected something else.
function Visual.on_wait_exit()
  Registers.clear_pending()
  local operation = running
  running = nil
  if not operation then return end
  local focused = hl.get_active_window()
  -- The arrows would move among the files.
  local has_left_field = focused and focused.address == operation.address and not Submap.may_edit()
  if has_left_field then return end
  local keys = {}
  for _, key in ipairs(SEL.deselect) do
    keys[#keys + 1] = { key[1], key[2], operation.window }
  end
  Hypr.send_burst(keys)
end

---Delete every line that the selection touches, as `D` and `X` do. Not for a terminal: Ctrl+C stops the program in it.
---No app tells which lines those are, so the keys that select them follow from the copied text. The result is copied as
---well, and cut only if it fits. Otherwise nothing is deleted.
function Visual.delete_lines()
  VimCount.clear()
  local active = hl.get_active_window()
  if not active then return end
  local window = "address:" .. active.address
  ---@type LineDelete
  local operation = { address = active.address, window = window }
  Submap.enter(Visual.WAIT_MODE)
  running = operation

  ---@type string|nil what to put back on the clipboard, nil while it is unchanged
  local previous
  ---@type string|nil what vim mode gives back when it ends
  local users_clipboard

  ---@return boolean
  local function may_go_on()
    -- A bind of the user's own can switch the submap without a hook of ours.
    local is_live = running == operation and Submap.active() == Visual.WAIT_MODE
    local focused = hl.get_active_window()
    return is_live and focused ~= nil and focused.address == operation.address and Submap.may_edit()
  end

  local function release()
    unfinished = nil
    local start = start_waiting
    start_waiting = nil
    if start then start() end
  end

  local function give_up()
    if running == operation then
      Visual.on_wait_exit()
      if Submap.current == Visual.WAIT_MODE then Hypr.normal() end
    end
    -- The exit from vim mode gives the user's clipboard back, and the copy can have come after that.
    local wanted = Submap.current == "reset" and users_clipboard or previous
    if not previous then return release() end
    Clipboard.write(wanted, nil, release)
  end

  ---@param step { [1]: string, [2]: string }
  local function send(step) Hypr.send(step[1], step[2], window) end

  local function cut()
    local command = Hypr.begin_command()
    local is_cut = false
    -- With `"_` the delete first reads the clipboard, and asks this command again before it cuts.
    local guarded = setmetatable({
      is_in_window = function() return command.is_in_window() and (is_cut or may_go_on()) end,
      drop = give_up,
      finish = function(mode)
        is_cut = true
        -- The mode ends here because the cut is done, not cancelled.
        running = nil
        command.finish(mode)
        release()
      end,
    }, { __index = command })
    Registers.handle_delete("NORMAL", guarded, nil, { linewise = true })
  end

  ---@param text  string  the selection
  ---@param caret "start"|"end"|nil  nil when the text has no line break
  local function select_and_cut(text, caret)
    -- A break at the end leads to a line of which nothing is selected.
    local touched = text:gsub("\n$", "")
    local breaks = count_breaks(touched)
    local keys = caret and keys_to_whole_lines(breaks, caret, touched ~= text) or SEL.line_from_end
    for _, key in ipairs(keys) do
      send(key)
    end
    Visual.copy_selection(window, may_go_on, function(lines)
      local has_lines = lines and lines:find(touched, 1, true) and count_breaks(lines) == breaks
      local may_be_unselected = lines == text and is_too_short_to_tell(text)
      if not has_lines or may_be_unselected or not may_go_on() then return give_up() end
      if Registers.get_pending() ~= "_" then return cut() end
      -- That keeps what is on the clipboard, which must not be the copy.
      Clipboard.write(previous, nil, function()
        if not may_go_on() then return give_up() end
        cut()
      end)
    end, { extra_ms = #keys * MS_PER_KEY })
  end

  ---Find out which end of the selection the caret is at, from the text after one more Shift+arrow. In LibreOffice a
  ---plain Left does not go to the start of the selection, so that would not tell.
  ---This also tells a selection from none in an editor that then copies the line: there the arrow selects one character.
  ---@param text string  not `is_too_short_to_tell`, or with a break before its one character
  ---@param cb fun(is_selection: boolean, caret: "start"|"end"|nil)
  local function find_caret(text, cb)
    local function probe(step, back, on_copied)
      send(step)
      Visual.copy_selection(window, may_go_on, function(after)
        if not after or not may_go_on() then return give_up() end
        if after ~= text then send(back) end
        on_copied(after)
      end)
    end
    probe(SEL.prev_char, SEL.next_char, function(after)
      if after ~= text then
        local lost, gained = missing_step(text, after), missing_step(after, text)
        local caret = lost == "last" and "end" or gained == "first" and "start" or nil
        return cb((lost or gained) ~= nil, caret)
      end
      -- At the start of the document there is nothing more to select.
      probe(SEL.next_char, SEL.prev_char, function(after_next)
        local lost = missing_step(text, after_next)
        cb(lost ~= nil, lost == "first" and "start" or nil)
      end)
    end)
  end

  local function start()
    if running ~= operation then return end
    unfinished = operation
    -- The copy would hide the last cut from its register.
    Registers.settle(function()
      if not may_go_on() then return give_up() end
      users_clipboard = Clipboard.has_pre_vim() and Utils.read_head(Clipboard.pre_vim_path()) or nil
      local previous_path = Utils.tmp_path("clip")
      Visual.copy_selection(window, may_go_on, function(text)
        previous = take_file(previous_path)
        -- Nothing in empty lines can be cut.
        local has_text = text and text:find("[^\n]")
        if not has_text or not may_go_on() then return give_up() end
        local is_one_line = not text:find("\n", 1, true)
        -- On such a line Home and End go to the wrong end of the selection in GTK, and so to other lines.
        if not is_one_line and text:find(RIGHT_TO_LEFT) then return give_up() end
        if is_too_short_to_tell(text) then
          local may_be_unselected = text:sub(-1) == "\n"
          if may_be_unselected then return give_up() end
          if is_one_line then return select_and_cut(text) end
        end
        find_caret(text, function(is_selection, caret)
          if not is_selection or not (is_one_line or caret) then return give_up() end
          select_and_cut(text, not is_one_line and caret or nil)
        end)
      end, { previous_path = previous_path })
    end)
  end

  if unfinished then
    start_waiting = start
    return
  end
  start()
end

return Visual
