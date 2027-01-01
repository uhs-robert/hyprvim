-- vim/features/find_char.lua
-- f/F/t/T and ;/, within the current line.
-- No app tells where its caret is, so the text from the caret to the line edge is selected, read through the primary
-- selection and let go again. Arrow presses then take the caret to the character. After an operator, Shift and the arrows
-- select up to it instead, that is read as well, and the operator cuts or copies it if it is the text that was meant.

local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local Window = require("hyprvim.hypr.window") ---@class HyprVimWindow
local Callback = require("hyprvim.lib.callback") ---@class Callback
local Utils = require("hyprvim.lib.utils") ---@class HyprVimUtils
local VimCount = require("hyprvim.vim.lib.count") ---@class VimCount
local Registers = require("hyprvim.vim.features.registers") ---@class Registers
local exit_vim = require("hyprvim.vim.exit")
local SEL = require("hyprvim.vim.lib.motion.shortcuts").SELECT

--- @class FindChar
local FindChar = {}

---@class CharMotion
---@field is_backward boolean  F and T
---@field is_till     boolean  t and T, which stop next to the character
---@field char?       string   set once it is typed

---An operator that acts on the text up to the character.
---@class FindOperator
---@field key         "d"|"c"|"y"
---@field return_mode string
---@field apply       fun(command: HyprVimPendingCommand, let_go?: Shortcut[])  cuts or copies the selected text; let_go: the keys that end the selection after a copy, if Left does not

-- At the line edge nothing gets selected and no app reports that, so this is also how long the keys are held there.
local SELECTION_TIMEOUT_S = 0.3
-- For a hyprctl that never calls back.
local HOLD_TIMEOUT_MS = 1500
-- GTK 4 needs 0.3 s for 220 Shift+arrows on one row, and more per key the longer the selection gets.
local MS_PER_SELECTING_KEY = 4
-- A GTK app whose primary selection is taken away drops the selected text and leaves the caret at its end. So the app
-- must handle the arrows first, and a repeated `;` must not start at this very moment.
local EMPTY_PRIMARY_MS = 500

-- Code points that belong to the character before them: combining marks, joiners, variation selectors, skin tones, tags.
local COMBINING = {
  { 0x0300, 0x036F },
  { 0x0483, 0x0489 },
  { 0x0591, 0x05BD },
  { 0x05BF, 0x05BF },
  { 0x05C1, 0x05C2 },
  { 0x05C4, 0x05C5 },
  { 0x0610, 0x061A },
  { 0x064B, 0x065F },
  { 0x0670, 0x0670 },
  { 0x06D6, 0x06DC },
  { 0x0900, 0x0903 },
  { 0x093A, 0x093C },
  { 0x093E, 0x094F },
  { 0x0E31, 0x0E31 },
  { 0x0E34, 0x0E3A },
  { 0x0E47, 0x0E4E },
  { 0x1AB0, 0x1AFF },
  { 0x1DC0, 0x1DFF },
  { 0x200C, 0x200D },
  { 0x20D0, 0x20FF },
  { 0xFE00, 0xFE0F },
  { 0xFE20, 0xFE2F },
  { 0x1F3FB, 0x1F3FF },
  { 0xE0020, 0xE007F },
}
local ZERO_WIDTH_JOINER = 0x200D

-- Scripts written from right to left, and Indic ones, whose letters can join. Apps disagree on how far an arrow goes
-- there, so an edit could take the wrong text.
local UNSURE_STEPS = {
  { 0x0590, 0x08FF },
  { 0x0900, 0x0DFF },
  { 0x200E, 0x200F },
  { 0x202A, 0x202E },
  { 0x2066, 0x2069 },
  { 0xFB1D, 0xFDFF },
  { 0xFE70, 0xFEFC },
  { 0x10800, 0x10FFF },
  { 0x1E800, 0x1EFFF },
}

---@param code_point integer
---@param ranges     {[1]: integer, [2]: integer}[]
---@return boolean
local function is_in_ranges(code_point, ranges)
  for _, range in ipairs(ranges) do
    if code_point >= range[1] and code_point <= range[2] then return true end
  end
  return false
end

---Whether an arrow press can pass more or less than one of the `caret_steps` in some apps.
---@param text string
---@return boolean
function FindChar.has_unsure_steps(text)
  if not utf8.len(text) then return true end
  for _, code_point in utf8.codes(text) do
    if is_in_ranges(code_point, UNSURE_STEPS) then return true end
  end
  return false
end

---@param code_point integer
---@return boolean
local function is_flag_half(code_point) return code_point >= 0x1F1E6 and code_point <= 0x1F1FF end

---Split text into the pieces that one arrow press passes.
---@param text string
---@return string[]
function FindChar.caret_steps(text)
  if not utf8.len(text) then return {} end
  local steps, previous, flag_halves = {}, nil, 0
  for _, code_point in utf8.codes(text) do
    local completes_flag = is_flag_half(code_point) and flag_halves % 2 == 1
    local joins = previous and (is_in_ranges(code_point, COMBINING) or previous == ZERO_WIDTH_JOINER or completes_flag)
    if joins then
      steps[#steps] = steps[#steps] .. utf8.char(code_point)
    else
      steps[#steps + 1] = utf8.char(code_point)
    end
    flag_halves = is_flag_half(code_point) and flag_halves + 1 or 0
    previous = code_point
  end
  return steps
end

---@generic T
---@param list T[]
---@return T[]
local function reversed(list)
  local result = {}
  for i = #list, 1, -1 do
    result[#result + 1] = list[i]
  end
  return result
end

---Whether a find stops at this character. As in vim, a combining mark does not matter: `fe` finds the é made of two parts.
---@param step string
---@param char string
---@return boolean
local function is_match(step, char) return step:sub(1, #char) == char end

---Arrow presses from the caret to the count-th match.
---@param steps     string[]    `caret_steps` from the caret on, in the direction of the motion
---@param motion    CharMotion
---@param count     integer
---@param is_repeat boolean     for ; and ,
---@return integer|nil  nil when there are fewer matches
local function presses_to(steps, motion, count, is_repeat)
  -- Forward, the first one is the character under the cursor, which vim does not search.
  local first = motion.is_backward and 1 or 2
  -- As in vim, `;` after `t` passes a match right next to the cursor. It would never move again otherwise.
  if is_repeat and motion.is_till and count == 1 and is_match(steps[first] or "", motion.char) then
    first = first + 1
  end

  for i = first, #steps do
    if is_match(steps[i], motion.char) then count = count - 1 end
    if count == 0 then
      local presses = motion.is_backward and i or i - 1
      return motion.is_till and presses - 1 or presses
    end
  end
end

---Find the target of a motion in the text between the caret and the line edge.
---@param text      string      in reading order
---@param motion    CharMotion
---@param count     integer
---@param is_repeat boolean     for ; and ,
---@return integer|nil presses  arrow presses from the caret to the target, nil when there are fewer matches
---@return integer     to_edge  arrow presses from the caret to the line edge
function FindChar.locate(text, motion, count, is_repeat)
  local steps = FindChar.caret_steps(text)
  if motion.is_backward then steps = reversed(steps) end
  return presses_to(steps, motion, count, is_repeat), #steps
end

---@type string|nil file with the text that the newest find has read or is about to
local newest_text

---Empty the primary selection if the text is still there. A password field in Chromium shares its real text.
---@param path string  file with the text, which can still change until then; it is removed
local function empty_primary_later(path)
  hl.timer(function()
    -- A later find may have selected the same text by now, and empties it as well.
    if newest_text ~= path then return os.remove(path) end
    -- After a miss `v$` selects the same text, and a GTK app would drop it.
    local may_have_selection = Submap.kind(Submap.current) == "text" and Submap.current ~= "NORMAL"
    if may_have_selection then return empty_primary_later(path) end
    local file = Utils.sh_escape(path)
    Hypr.exec(
      "wl-paste --primary --no-newline 2>/dev/null | cmp -s - "
        .. file
        .. " && wl-copy --primary --clear; rm -f "
        .. file
    )
  end, { timeout = EMPTY_PRIMARY_MS, type = "oneshot" })
end

---Select from the caret to the line edge and read it.
---@param select fun(): boolean     sends the key that selects, unless the find has ended; whether it did
---@param cb     fun(text: string, path: string, is_all: boolean)  text: "" at the line edge and in an app that does not share its selection; path: see `empty_primary_later`; is_all: no text beyond the line is selected
local function read_to_line_edge(select, cb)
  local path = Utils.tmp_path("find-char")
  newest_text = path
  local wait_for_text =
    [[while ! [ -s "$0" ]; do wl-paste --primary --no-newline >"$0" 2>/dev/null || sleep 0.005; done]]
  local has_selected = false
  local call = Callback.register(function()
    local file = io.open(path, "r")
    local text = file and file:read("*a") or ""
    if file then file:close() end
    -- Otherwise the text is a selection of the user's own.
    if has_selected then
      empty_primary_later(path)
    else
      os.remove(path)
    end
    local line_text = text:match("^[^\r\n]*")
    cb(line_text, path, line_text == text)
  end)
  Hypr.exec(table.concat({
    -- or an older selection would be read
    "wl-copy --primary --clear",
    "hyprctl eval " .. Utils.sh_escape((Callback.register(function() has_selected = select() end))),
    string.format("timeout %s sh -c %s %s", SELECTION_TIMEOUT_S, Utils.sh_escape(wait_for_text), Utils.sh_escape(path)),
    "hyprctl eval " .. Utils.sh_escape(call),
  }, "; "))
end

---@param class string
---@return boolean
local function is_libreoffice(class)
  class = class:lower()
  return class:find("libreoffice", 1, true) ~= nil or class:find("^soffice") ~= nil
end

---Keys that let go of the text to the line edge and take the caret to the target.
---@param text    string
---@param motion  CharMotion
---@param presses integer  from where the caret was to the target; 0 puts it back
---@param to_edge integer  from where the caret was to the line edge
---@param class   string   of the window
---@return Shortcut[]
local function keys_to_target(text, motion, presses, to_edge, class)
  local ahead, back, edge = "RIGHT", "LEFT", "END"
  if motion.is_backward then
    ahead, back, edge = "LEFT", "RIGHT", "HOME"
  end
  -- At the line edge this stays put. An app that does not share its selection drops it, and an arrow could leave the line.
  if text == "" then return { { "", edge } } end

  local keys
  if is_libreoffice(class) then
    -- An arrow would go on from the line edge there, not back to where the selection began.
    keys, ahead, presses = { { "", edge } }, back, to_edge - presses
  else
    keys = { { "", back } }
  end
  for _ = 1, presses do
    keys[#keys + 1] = { "", ahead }
  end
  return keys
end

---The part of the text to the line edge that an operator acts on.
---@param text   string
---@param motion CharMotion
---@param length integer  arrow presses that the part takes
---@return string
local function part_next_to_caret(text, motion, length)
  local steps = FindChar.caret_steps(text)
  local first = motion.is_backward and #steps - length + 1 or 1
  return table.concat(steps, "", first, first + length - 1)
end

---@param path string
---@param text string
local function write_file(path, text)
  local file = io.open(path, "w")
  if not file then return end
  file:write(text)
  file:close()
end

---Wait until the selected text is the one in the file. In a line that starts with Hebrew or Arabic, GTK and Qt can take
---the arrows the other way round, and the text read before does not show it.
---@param path   string
---@param length integer  Shift+arrows that the app has to handle first
---@param cb     fun(is_expected: boolean)  called once, false at the time limit
local function check_selection(path, length, cb)
  local extra_ms = length * MS_PER_SELECTING_KEY
  local is_over = false
  local function finish(is_expected)
    if is_over then return end
    is_over = true
    cb(is_expected)
  end
  local _, answer = Callback.register(finish)
  local wait_for_match = [[while ! wl-paste --primary --no-newline 2>/dev/null | cmp -s - "$0"; do sleep 0.005; done]]
  Hypr.exec(
    string.format(
      'timeout %s sh -c %s %s && is_expected=true || is_expected=false; hyprctl eval "%s($is_expected)"',
      SELECTION_TIMEOUT_S + extra_ms / 1000,
      Utils.sh_escape(wait_for_match),
      Utils.sh_escape(path),
      answer
    )
  )
  hl.timer(function() finish(false) end, { timeout = HOLD_TIMEOUT_MS + extra_ms, type = "oneshot" })
end

---How to select the text of an operator.
---@class FindSelection
---@field approach integer     presses from where the caret was to where the selecting starts
---@field keys     Shortcut[]  that select from there
---@field let_go?  Shortcut[]  that leave the caret at the start of the text, if Left does not
---@field undo     Shortcut[]  that let go and leave the caret where it was

---@param motion CharMotion
---@param length integer  arrow presses that the text takes
---@param class  string   of the window
---@return FindSelection
local function selection_of(motion, length, class)
  local approach, step = 0, motion.is_backward and SEL.prev_char or SEL.next_char
  local let_go, undo = nil, { { "", motion.is_backward and "RIGHT" or "LEFT" } }
  if is_libreoffice(class) then
    -- An arrow goes on from the caret there. So the caret has to end at the start of the text, where Right and Left cancel out.
    approach, step = motion.is_backward and 0 or length, SEL.prev_char
    let_go = { { "", "RIGHT" }, { "", "LEFT" } }
    undo = let_go
    if motion.is_backward then
      undo = {}
      for _ = 1, length do
        undo[#undo + 1] = { "", "RIGHT" }
      end
    end
  end
  local keys = {}
  for _ = 1, length do
    keys[#keys + 1] = step
  end
  return { approach = approach, keys = keys, let_go = let_go, undo = undo }
end

---A motion that still waits for its character.
---@type { motion: CharMotion, count: integer, operator: FindOperator|nil }|nil
local asked
---@type CharMotion|nil what ; and , repeat
local last

---A find on its way. Its mode holds the keys, which would act on the selected text.
---@type { holds_mode: boolean, leaves_vim: boolean, operator: FindOperator|nil }|nil
local running

---The find that uses the primary selection. After its mode has ended it is no longer `running`, but its app can still
---change that selection, which a newer find would take for its own.
---@type table|nil
local unfinished
---@type fun()[] start the finds that wait for it; all but the last have been cancelled since
local waiting = {}

---@param operator FindOperator|nil
local function enter_mode(operator)
  -- An edit belongs to the window it was typed in.
  Submap.registry["F-CHAR"].on_other_window = operator and "NORMAL" or nil
  Submap.enter("F-CHAR")
end

---@param motion    CharMotion
---@param count     integer
---@param is_repeat boolean
---@param operator? FindOperator
local function run(motion, count, is_repeat, operator)
  local active = hl.get_active_window()
  if not active then
    if operator then Registers.clear_pending() end
    return Hypr.normal()
  end
  enter_mode(operator)
  local find = { holds_mode = true, leaves_vim = false, operator = operator }
  running = find
  local address, class = active.address, active.class
  local window = "address:" .. address

  ---@return boolean
  local function has_focus()
    local focused = hl.get_active_window()
    return focused ~= nil and focused.address == address
  end

  ---Whether nothing has changed since the user typed the command that would make its edit wrong.
  ---@return boolean
  local function may_apply()
    -- A bind of the user's own can switch the submap without a hook of ours.
    local is_live = find.holds_mode and Submap.active() == "F-CHAR"
    return is_live and not find.leaves_vim and has_focus() and Submap.may_edit()
  end

  ---@param keys Shortcut[]
  local function send(keys)
    -- The arrows would move among the files.
    local has_left_field = has_focus() and not Submap.may_edit()
    if has_left_field then return end
    for _, key in ipairs(keys) do
      Hypr.send(key[1], key[2], window)
    end
  end

  ---Let the next find start.
  local function release()
    if unfinished ~= find then return end
    unfinished = nil
    local starts = waiting
    waiting = {}
    for _, start in ipairs(starts) do
      start()
    end
  end

  local function leave_mode()
    if running == find then running = nil end
    if operator and find.holds_mode then Registers.clear_pending() end
    -- Also when the focus has brought another mode since.
    if find.leaves_vim then return exit_vim() end
    local is_replaced = operator and Submap.active() ~= "F-CHAR"
    if find.holds_mode and not is_replaced then Hypr.normal() end
  end

  local function finish()
    leave_mode()
    release()
  end

  ---Let the operator act on the `length` characters up to the target. The text to the line edge is still selected.
  ---@param text    string
  ---@param length  integer
  ---@param to_edge integer
  ---@param path    string
  ---@param is_all  boolean  see `read_to_line_edge`
  local function edit(text, length, to_edge, path, is_all)
    local selection = selection_of(motion, length, class)
    local back_to_start = keys_to_target(text, motion, 0, to_edge, class)
    -- The right text is selected already then, and read. The caret is not at its start as `let_go` expects, though.
    local is_whole_text = is_all and length == to_edge and not is_libreoffice(class)
    local undo = is_whole_text and back_to_start or selection.undo

    ---@param command HyprVimPendingCommand
    local function apply(command)
      local function abandon()
        send(undo)
        finish()
      end
      if not may_apply() then return abandon() end
      -- `"*` puts its text in the primary selection on purpose.
      if Registers.get_pending() == "*" then write_file(path, "") end
      local is_applied = false
      -- With `"_` the operator first reads the clipboard, and asks this command again before it edits.
      local guarded = setmetatable({
        is_in_window = function() return command.is_in_window() and (is_applied or may_apply()) end,
        drop = abandon,
        finish = function(mode)
          is_applied = true
          if running == find then running = nil end
          command.finish(mode)
          release()
        end,
      }, { __index = command })
      operator.apply(guarded, selection.let_go)
    end

    local has_waited = false
    -- The cut would hide the last one from its register.
    Registers.settle(function()
      if not may_apply() then
        send(back_to_start)
        return finish()
      end
      local command = Hypr.begin_command()
      -- In the time it waited, the mouse can have selected something else.
      if is_whole_text and not has_waited then return apply(command) end

      if not is_whole_text then
        write_file(path, part_next_to_caret(text, motion, length))
        send(keys_to_target(text, motion, selection.approach, to_edge, class))
        send(selection.keys)
      end
      check_selection(path, length, function(is_expected)
        if is_expected then return apply(command) end
        send(undo)
        finish()
      end)
    end)
    has_waited = true
  end

  ---Act on no text, as `cTx` does right behind an x.
  local function edit_nothing()
    if operator.key == "y" then Registers.yank_nothing() end
    Registers.clear_pending()
    running = nil
    Submap.enter(operator.return_mode)
    release()
  end

  local is_selected, is_over = false, false
  ---@param text  string
  ---@param path?   string
  ---@param is_all? boolean
  local function land(text, path, is_all)
    if is_over then return end
    is_over = true
    local presses, to_edge = FindChar.locate(text, motion, count, is_repeat)
    local is_edit = operator and is_selected and presses and may_apply() and not FindChar.has_unsure_steps(text)
    -- F and T leave the character under the cursor alone, f and t include the one they land on.
    local length = is_edit and (motion.is_backward and presses or presses + 1) or 0
    if length > 0 then return edit(text, length, to_edge, path, is_all) end

    if is_selected then send(keys_to_target(text, motion, not operator and presses or 0, to_edge, class)) end
    if is_edit then return edit_nothing() end
    finish()
  end

  local function start()
    local is_cancelled = not find.holds_mode or find.leaves_vim
    if is_cancelled then return finish() end
    unfinished = find
    read_to_line_edge(function()
      is_selected = find.holds_mode and not is_over and (not operator or may_apply())
      local shortcut = motion.is_backward and SEL.to_bol or SEL.to_eol
      if is_selected then Hypr.send(shortcut[1], shortcut[2], window) end
      return is_selected
    end, land)
    hl.timer(function() land("") end, { timeout = HOLD_TIMEOUT_MS, type = "oneshot" })
  end

  if not unfinished then return start() end
  waiting[#waiting + 1] = start
end

---Send a find to the vim or shell in a terminal, which knows its own line.
---@param count     integer
---@param keys      Shortcut[]
---@param operator? FindOperator
local function send_to_terminal(count, keys, operator)
  local burst = {}
  if count > 1 then
    for digit in tostring(count):gmatch("%d") do
      burst[#burst + 1] = { "", digit }
    end
  end
  if operator then burst[#burst + 1] = { "", operator.key } end
  for _, key in ipairs(keys) do
    burst[#burst + 1] = key
  end
  -- A burst, because a key sent from its own bind loses its key-up, and the terminal then repeats it.
  if not operator then return Hypr.send_burst(burst) end
  Registers.clear_pending()
  -- INSERT lets the next keys through, so it must not start ahead of these.
  Hypr.send_burst(burst, function(command) command.finish(operator.return_mode) end)
end

---Return a bind action that waits for the character of f, F, t or T.
---@param motion    CharMotion
---@param operator? FindOperator
---@return fun()
local function ask(motion, operator)
  return function()
    asked = { motion = motion, count = VimCount.get(), operator = operator }
    enter_mode(operator)
  end
end

---Return a bind action for ; or ,.
---@param is_reverse boolean
---@param operator?  FindOperator
---@return fun()
local function again(is_reverse, operator)
  return function()
    local count = VimCount.get()
    if Window.is_terminal() then
      return send_to_terminal(count, { { "", is_reverse and "COMMA" or "SEMICOLON" } }, operator)
    end
    if not last then
      if not operator then return end
      Registers.clear_pending()
      return Hypr.normal()
    end
    local motion = { char = last.char, is_till = last.is_till, is_backward = last.is_backward ~= is_reverse }
    run(motion, count, true, operator)
  end
end

---The bind actions of f, F, t, T, ; and , after an operator, or without one as plain motions.
---@param operator? FindOperator
function FindChar.actions(operator)
  -- stylua: ignore
  return {
    forward       = ask({ is_backward = false, is_till = false }, operator),
    backward      = ask({ is_backward = true,  is_till = false }, operator),
    till_forward  = ask({ is_backward = false, is_till = true },  operator),
    till_backward = ask({ is_backward = true,  is_till = true },  operator),
    next          = again(false, operator),
    previous      = again(true, operator),
  }
end

for name, action in pairs(FindChar.actions()) do
  FindChar[name] = action
end

---Called from the F-CHAR submap with the typed character and its chord.
---@param char string
---@param mods string
---@param key  string
function FindChar.take(char, mods, key)
  if running or not asked then return end
  local motion, count, operator = asked.motion, asked.count, asked.operator
  asked = nil
  last = { char = char, is_backward = motion.is_backward, is_till = motion.is_till }
  if not Window.is_terminal() then return run(last, count, false, operator) end
  local command = { last.is_backward and "SHIFT" or "", last.is_till and "t" or "f" }
  send_to_terminal(count, { command, { mods, key } }, operator)
  if not operator then Hypr.normal() end
end

---Escape or Backspace in F-CHAR.
function FindChar.cancel()
  if running then return end
  Hypr.normal()
end

---Leave vim mode, but not before a find on its way has let go of the text: the next key would replace it in the app.
function FindChar.exit_vim()
  if not (running and running.holds_mode) then return exit_vim() end
  running.leaves_vim = true
end

---Another mode has taken over, or vim mode is off. A find on its way still puts the caret back, but is no longer
---`running`, so the next one can be typed. That one starts once this one has let go.
function FindChar.on_mode_exit()
  local operator = asked and asked.operator or running and running.operator
  if operator then Registers.clear_pending() end
  asked = nil
  if running then running.holds_mode = false end
  running = nil
end

return FindChar
