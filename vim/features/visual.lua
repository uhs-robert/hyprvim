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

-- The keys would change the selection.
local WAIT_MODE = Registers.WAIT_MODE

local COPY_TIMEOUT_S = 0.3
-- Shell condition: an app offers text on the clipboard.
local HAS_TEXT = "wl-paste --list-types 2>/dev/null | grep -qE '^text/|STRING'"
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
--- @field keeps_image? boolean  put an image in `previous_path`, also when a text comes with it, as with one copied in a browser
--- @field with_primary? boolean  compare the text with the primary selection as it was before the copy

--- @class CopyResult
--- @field text? string  nil when the app has not handed over all of a text within the time limit
--- @field is_empty? boolean  it has not even offered one, as with nothing selected, in a password field, or while it hangs
--- @field is_primary? boolean  the text was the primary selection as well

---Copy the selection and wait until its text is on the clipboard.
---@param window string  selector of the window to copy in
---@param may_copy fun(): boolean  asked right before the copy key is sent
---@param cb fun(text: string|nil, result: CopyResult)
---@param opts? CopyOptions
function Visual.copy_selection(window, may_copy, cb, opts)
  opts = opts or {}
  local extra_ms = opts.extra_ms or 0
  local text_path = Utils.tmp_path("selection")
  local is_over, is_sent = false, false
  ---@param is_clipboard_empty? boolean
  ---@param is_primary? boolean
  local function finish(is_clipboard_empty, is_primary)
    if is_over then return end
    is_over = true
    local text = take_file(text_path)
    cb(text, { text = text, is_empty = not text and is_sent and is_clipboard_empty, is_primary = is_primary })
  end

  local copy = Callback.register(function()
    if is_over then return end
    if not may_copy() then return finish() end
    is_sent = true
    Hypr.send("CTRL", "c", window)
  end)
  -- The time limit can stop wl-paste halfway, so the file gets its name only once it is whole. Without a type it could
  -- get Chromium's own data from an editor that copies an empty line.
  local wait_for_text =
    [[until wl-paste --type text --no-newline >"$0-part" 2>/dev/null && [ -s "$0-part" ] && mv "$0-part" "$0"; do sleep 0.005; done]]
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
    -- A text that the app has offered but not handed over is there as well.
    string.format("[ -e %s ] || %s || is_empty=true", Utils.sh_escape(text_path), HAS_TEXT),
  }, "; ")
  local primary_path = Utils.sh_escape(text_path .. "-primary")
  if opts.with_primary then
    command = string.format("%s; cmp -s %s %s && is_primary=true", command, primary_path, Utils.sh_escape(text_path))
  end
  if opts.previous_path then
    local path = Utils.sh_escape(opts.previous_path)
    local type_flag = opts.keeps_image and '${image:+--type "$image"}' or ""
    local save = string.format("timeout %s wl-paste --no-newline %s 2>/dev/null >%s", COPY_TIMEOUT_S, type_flag, path)
    if opts.keeps_image then save = "image=$(wl-paste --list-types 2>/dev/null | grep -m1 '^image/'); " .. save end
    -- 124: timeout has stopped it. An empty clipboard is an error of another number.
    command = string.format("%s; if [ $? -eq 124 ]; then rm -f %s; else %s; fi", save, path, command)
  end
  if opts.with_primary then
    -- Read first: with nothing selected, Chromium puts the copied line there as well.
    local read_primary = "timeout 0.1 wl-paste --primary --no-newline 2>/dev/null >"
    command = string.format("%s%s; %s; rm -f %s", read_primary, primary_path, command, primary_path)
  end
  local _, finish_name = Callback.register(finish)
  local answer = string.format('hyprctl eval "%s(${is_empty:-false}, ${is_primary:-false})"', finish_name)
  -- After an early end nobody takes the file.
  Hypr.exec(command .. "; " .. answer .. "; rm -f " .. Utils.sh_escape(text_path))
  hl.timer(function() finish() end, { timeout = ANSWER_TIMEOUT_MS + extra_ms, type = "oneshot" })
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
Visual.RIGHT_TO_LEFT = "[\xD6-\xDF]"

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

---An edit of the selection on its way.
---@class SelectionEdit
---@field address string  of the window it was typed in
---@field window  string  selector of that window
---@field has_selection boolean  whether to let go of the text when it is cancelled
---@field previous? string  what to put back on the clipboard, nil while it is unchanged
---@field release_clipboard? fun()  lets the commands typed since use the clipboard, nil while this edit does not hold it
---@field may_go_on fun(): boolean
---@field give_up fun()  leave the text as it is
---@field send fun(step: Shortcut)

---The one that holds the keys. Once its mode has ended it is cancelled for good, also when a newer one holds them again.
---@type SelectionEdit|nil
local running

---Called when the wait mode ends. Lets go of the text at once: any later, the user can have selected something else.
function Visual.on_wait_exit()
  Registers.clear_pending()
  local operation = running
  running = nil
  if not operation or not operation.has_selection then return end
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

---Hold the keys for an edit.
---@param has_selection boolean
---@param holds_no_keys? boolean  for an edit asked for outside the text modes: it enters no mode, which the app can
---refuse. Only the focus is checked then, and giving up leaves the selection and the mode as they are
---@return SelectionEdit|nil  nil when no window has the focus
function Visual.begin_edit(has_selection, holds_no_keys)
  local active = hl.get_active_window()
  if not active then return end
  ---@type SelectionEdit
  local edit = { address = active.address, window = "address:" .. active.address, has_selection = has_selection }
  if not holds_no_keys then
    Submap.enter(WAIT_MODE)
    running = edit
  end

  function edit.may_go_on()
    local focused = hl.get_active_window()
    local has_focus = focused ~= nil and focused.address == edit.address
    if holds_no_keys then return has_focus end
    -- A bind of the user's own can switch the submap without a hook of ours.
    local is_live = running == edit and Submap.active() == WAIT_MODE
    return is_live and has_focus and Submap.may_edit()
  end

  function edit.give_up()
    if running == edit then
      Visual.on_wait_exit()
      if Submap.current == WAIT_MODE then Hypr.normal() end
    end
    if not edit.release_clipboard then return end
    if not edit.previous then return edit.release_clipboard() end
    Clipboard.write(edit.previous, nil, edit.release_clipboard)
  end

  function edit.send(step) Hypr.send(step[1], step[2], edit.window) end
  return edit
end

---Copy the selection for an edit that has just begun.
---@param edit SelectionEdit
---@param cb fun(text: string|nil, result: CopyResult)
---@param opts? CopyOptions  `previous_path` is set here
local function read_selection(edit, cb, opts)
  -- The copy would hide the last cut from its register.
  Registers.settle_for_write(function()
    if not edit.may_go_on() then return edit.give_up() end
    edit.release_clipboard = Registers.hold_clipboard()
    local previous_path = Utils.tmp_path("clip")
    opts = opts or {}
    opts.previous_path = previous_path
    Visual.copy_selection(edit.window, edit.may_go_on, function(text, result)
      edit.previous = take_file(previous_path)
      cb(text, result)
    end, opts)
  end)
end

---Copy again after one more Shift+arrow, and take that step back.
---@param edit SelectionEdit
---@param text string  the selection before the step
---@param step Shortcut
---@param back Shortcut
---@param cb fun(after: string)
local function copy_after_step(edit, text, step, back, cb)
  edit.send(step)
  Visual.copy_selection(edit.window, edit.may_go_on, function(after)
    if not after or not edit.may_go_on() then return edit.give_up() end
    if after ~= text then edit.send(back) end
    cb(after)
  end)
end

---Delete every line that the selection touches, as `D` and `X` do. Not for a terminal: Ctrl+C stops the program in it.
---No app tells which lines those are, so the keys that select them follow from the copied text. The result is copied as
---well, and cut only if it fits. Otherwise nothing is deleted.
function Visual.delete_lines()
  VimCount.clear()
  local edit = Visual.begin_edit(true)
  if not edit then return end
  local may_go_on, give_up = edit.may_go_on, edit.give_up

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
        edit.release_clipboard()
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
      edit.send(key)
    end
    Visual.copy_selection(edit.window, may_go_on, function(lines)
      local has_lines = lines and lines:find(touched, 1, true) and count_breaks(lines) == breaks
      local may_be_unselected = lines == text and is_too_short_to_tell(text)
      if not has_lines or may_be_unselected or not may_go_on() then return give_up() end
      if Registers.get_pending() ~= "_" then return cut() end
      -- That keeps what is on the clipboard, which must not be the copy.
      Clipboard.write(edit.previous, nil, function()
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
    copy_after_step(edit, text, SEL.prev_char, SEL.next_char, function(after)
      if after ~= text then
        local lost, gained = missing_step(text, after), missing_step(after, text)
        local caret = lost == "last" and "end" or gained == "first" and "start" or nil
        return cb((lost or gained) ~= nil, caret)
      end
      -- At the start of the document there is nothing more to select.
      copy_after_step(edit, text, SEL.next_char, SEL.prev_char, function(after_next)
        local lost = missing_step(text, after_next)
        cb(lost ~= nil, lost == "first" and "start" or nil)
      end)
    end)
  end

  read_selection(edit, function(text)
    -- Nothing in empty lines can be cut.
    local has_text = text and text:find("[^\n]")
    if not has_text or not may_go_on() then return give_up() end
    local is_one_line = not text:find("\n", 1, true)
    -- On such a line Home and End go to the wrong end of the selection in GTK, and so to other lines.
    if not is_one_line and text:find(Visual.RIGHT_TO_LEFT) then return give_up() end
    if is_too_short_to_tell(text) then
      local may_be_unselected = text:sub(-1) == "\n"
      if may_be_unselected then return give_up() end
      if is_one_line then return select_and_cut(text) end
    end
    find_caret(text, function(is_selection, caret)
      if not is_selection or not (is_one_line or caret) then return give_up() end
      select_and_cut(text, not is_one_line and caret or nil)
    end)
  end)
end

---Tell a selection from none in an editor that then copies the line of the caret. After one more Shift+arrow, a single
---character is selected there if nothing was before.
---@param edit SelectionEdit
---@param text string  what was copied
---@param has_moved boolean  the selection was made or changed with keys
---@param is_primary boolean  the text was the primary selection as well, which keeps the last one also when nothing is selected
---@param cb fun(is_selection: boolean)
local function tell_selection(edit, text, has_moved, is_primary, cb)
  local function is_steps(part, count) return #part < 100 and #FindChar.caret_steps(part) == count end

  local spans_lines = text:find("\n.") ~= nil
  -- An empty line and a line break look the same, also after the step.
  if text == "\n" then return cb(false) end
  -- Vim takes the character under the cursor when nothing is selected, so on a line of one character both are right.
  if spans_lines or is_steps(text, 1) or (has_moved and is_primary) then return cb(true) end
  -- There the step back does not always return to the same place, and the paste would take the wrong text.
  if text:find(Visual.RIGHT_TO_LEFT) then return cb(has_moved or is_primary) end

  copy_after_step(edit, text, SEL.next_char, SEL.prev_char, function(after)
    if after:find(Visual.RIGHT_TO_LEFT) then return edit.give_up() end
    local is_unmoved = after == text
    if not is_unmoved and not is_steps(after, 1) then return cb(true) end
    -- A selection of two characters with the caret at its start has become its last one.
    local may_be_selection = is_unmoved or is_steps(text, 2) and text:sub(-#after) == after
    if not may_be_selection then return cb(false) end
    copy_after_step(edit, text, SEL.prev_char, SEL.next_char, function(before)
      local has_lost_last = is_unmoved and missing_step(text, before) == "last"
      cb(has_lost_last or not is_steps(before, 1))
    end)
  end)
end

---Read the selection for work outside this window, and leave the clipboard as it was. Not for a terminal, see
---`Visual.delete_lines`. Nothing happens if the app hands over only a part of the text.
---@param holds_no_keys boolean  see `Visual.begin_edit`
---@param cb fun(selected: string|nil)  nil when nothing is selected, or the app gives no text
function Visual.take_selection(holds_no_keys, cb)
  local edit = Visual.begin_edit(true, holds_no_keys)
  if not edit then return end

  ---@param selected string|nil
  local function finish(selected)
    local function done()
      if not edit.may_go_on() then return edit.give_up() end
      -- The caller leaves the mode, which must not let go of the text that it is going to replace.
      if running == edit then running = nil end
      edit.release_clipboard()
      cb(selected)
    end
    if not edit.previous then return done() end
    Clipboard.write(edit.previous, nil, done)
  end

  read_selection(edit, function(text, result)
    if not (text or result.is_empty) or not edit.may_go_on() then return edit.give_up() end
    if not text then return finish() end
    -- `has_moved` is false so that it probes: a wrong "nothing selected" costs more here than the probe.
    tell_selection(
      edit,
      text,
      false,
      result.is_primary == true,
      function(is_selection) finish(is_selection and text or nil) end
    )
  end, { with_primary = true, keeps_image = true })
end

-- GTK 4 and Writer read the clipboard while they go on with the next keys. An arrow sent at once would let go of the
-- selection, and the paste would put the text in next to it. No app tells when it is done.
local PASTE_MS = 100

---Put the old clipboard back, unless something else has changed it since.
---@param previous string
---@param pasted string  what this edit put there
---@param done fun()
local function put_back(previous, pasted, done)
  Clipboard.holds(pasted, function(is_unchanged)
    -- On a busy machine the answer can be missing. Then it is most likely still the text of this edit.
    if is_unchanged == false then return done() end
    Clipboard.write(previous, nil, done)
  end)
end

--- @class SelectionReplacement
--- @field transform fun(selected: string|nil): string|nil, Shortcut[]|nil  the text to paste over the selection ("" deletes it, nil leaves it), and keys that make the selection smaller first. It gets nil when nothing is selected or the app gives no text
--- @field has_moved boolean  see `tell_selection`
--- @field prepare? fun(cb: fun())  runs once the selection is read, before anything else can change the primary selection
--- @field on_paste? fun(selected: string|nil)  called with the paste key
--- @field keys_after? fun(): Shortcut[]  sent once the app has had time to put the text in; the keys are held until then
--- @field keeps_clipboard? boolean  put back what was on the clipboard, also an image
--- @field needs_selection? boolean  pasting with nothing selected would put in text that is there already, so a doubt leaves it as it is

---Replace the selection with what `transform` makes of it. Not for a terminal, see `Visual.delete_lines`.
---The paste is one key, so one undo brings the selection back. Nothing changes if the app hands over only a part of it.
---@param edit SelectionEdit
---@param replacement SelectionReplacement
---@param extra_ms? integer  more time for the app to copy
local function replace_selection(edit, replacement, extra_ms)
  ---@param text string  on the clipboard by now; "" deletes the selection
  ---@param selected string|nil
  ---@param shrinking_keys? Shortcut[]
  local function paste(text, selected, shrinking_keys)
    if not edit.may_go_on() then return edit.give_up() end
    for _, key in ipairs(shrinking_keys or {}) do
      edit.send(key)
    end
    local is_delete = text == ""
    edit.send(is_delete and { "", "Delete" } or { "CTRL", "v" })
    if replacement.on_paste then replacement.on_paste(selected) end
    if not is_delete then
      local restore = replacement.keeps_clipboard and function(done) put_back(edit.previous, text, done) end
      Registers.hold_paste(restore or nil)
    end
    -- From here on the mode ends because the edit is done, not cancelled.
    edit.has_selection = false
    local function finish()
      if running == edit then
        running = nil
        Hypr.normal()
      end
      edit.release_clipboard()
    end
    if not replacement.keys_after then return finish() end
    hl.timer(function()
      if edit.may_go_on() then
        for _, key in ipairs(replacement.keys_after()) do
          edit.send(key)
        end
      end
      finish()
    end, { timeout = PASTE_MS, type = "oneshot" })
  end

  ---@param selected string|nil  nil when nothing is selected or that is unknown
  ---@param is_unanswered? boolean  the app has copied nothing, and may still do so if it hangs
  local function replace(selected, is_unanswered)
    local text, shrinking_keys = replacement.transform(selected)
    local is_delete = text == ""
    if not text or is_delete and not selected then return edit.give_up() end
    -- If a late copy is on the clipboard by then, the paste puts the selection in place of itself, and no text is lost.
    local on_clipboard = is_delete and selected or text
    -- Urgent, because the keys are held, and the late copy of a hanging app would be overwritten.
    local unless = is_unanswered and HAS_TEXT or nil
    if not replacement.keeps_clipboard then
      return Clipboard.write(on_clipboard, unless, function() paste(text, selected, shrinking_keys) end, true)
    end
    Clipboard.write(on_clipboard, unless, function()
      Clipboard.holds(on_clipboard, function(is_ready)
        -- Another program has just copied something. It would take the place of the selection, and it stays.
        if is_ready == false then edit.previous = nil end
        if not is_ready then return edit.give_up() end
        paste(text, selected, shrinking_keys)
      end)
    end, true)
  end

  local prepare = replacement.prepare or function(cb) cb() end
  read_selection(edit, function(text, result)
    if not (text or result.is_empty) or not edit.may_go_on() then return edit.give_up() end
    prepare(function()
      if not edit.may_go_on() then return edit.give_up() end
      if not text then return replace(nil, true) end
      local is_primary = result.is_primary == true
      local function go_on()
        tell_selection(
          edit,
          text,
          replacement.has_moved,
          is_primary,
          function(is_selection) replace(is_selection and text or nil) end
        )
      end
      if is_primary or not replacement.needs_selection then return go_on() end
      -- `tell_selection` takes the copied line for a selection when it has only one character.
      if #FindChar.caret_steps(text:sub(1, 100)) == 1 then return edit.give_up() end
      -- Another program can have copied this text just now.
      Visual.copy_selection(edit.window, edit.may_go_on, function(again)
        if again ~= text or not edit.may_go_on() then return edit.give_up() end
        go_on()
      end)
    end)
  end, { with_primary = true, keeps_image = replacement.keeps_clipboard, extra_ms = extra_ms })
end

---Replace the selection, or the text that some keys select first. Ends in NORMAL.
---@param replacement SelectionReplacement
---@param selecting_keys? Shortcut[]
function Visual.transform_selection(replacement, selecting_keys)
  local edit = Visual.begin_edit(not selecting_keys)
  if not edit then return Hypr.normal() end
  if not selecting_keys then return replace_selection(edit, replacement) end
  -- The app can still be busy with the last paste.
  Registers.settle_for_write(function()
    if not edit.may_go_on() then return edit.give_up() end
    -- Without keys of its own: when the focus has moved, the burst would send a Left to the other window.
    Hypr.send_burst({}, function()
      if not edit.may_go_on() then return edit.give_up() end
      for _, key in ipairs(selecting_keys) do
        edit.send(key)
      end
      edit.has_selection = true
      replace_selection(edit, replacement, #selecting_keys * MS_PER_KEY)
    end, edit.give_up)
  end)
end

---Paste over the selection and save the text that goes, as `p` does. If the app copies nothing, the text is pasted and
---nothing is saved.
---@param kind DeleteKind
---@param has_moved boolean  the selection was made or changed with keys
function Visual.paste_over(kind, has_moved)
  local count = VimCount.get()
  local source = Registers.get_pending()
  Registers.clear_pending()
  local edit = Visual.begin_edit(true)
  if not edit then return end

  local content = ""
  replace_selection(edit, {
    has_moved = has_moved,
    -- Before the text that goes is saved: the source can be the register that gets it.
    prepare = function(cb)
      Registers.read(source, function(text)
        content = text
        cb()
      end)
    end,
    -- Repeated text and not repeated keys: that is one undo step.
    transform = function() return content:rep(count) end,
    on_paste = function(selected)
      if selected then Registers.save_replaced(selected, kind) end
    end,
  })
end

return Visual
