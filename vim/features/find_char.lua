-- vim/features/find_char.lua
-- f/F/t/T and ;/, within the current line.
-- No app tells where its caret is, so the text from the caret to the line edge is selected, read through the primary
-- selection and let go again. Arrow presses then take the caret to the character.

local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local Window = require("hyprvim.hypr.window") ---@class HyprVimWindow
local Callback = require("hyprvim.lib.callback") ---@class Callback
local Utils = require("hyprvim.lib.utils") ---@class HyprVimUtils
local VimCount = require("hyprvim.vim.lib.count") ---@class VimCount
local exit_vim = require("hyprvim.vim.exit")
local SEL = require("hyprvim.vim.lib.motion.shortcuts").SELECT

--- @class FindChar
local FindChar = {}

---@class CharMotion
---@field is_backward boolean  F and T
---@field is_till     boolean  t and T, which stop next to the character
---@field char?       string   set once it is typed

-- At the line edge nothing gets selected and no app reports that, so this is also how long the keys are held there.
local SELECTION_TIMEOUT_S = 0.3
-- For a hyprctl that never calls back.
local HOLD_TIMEOUT_MS = 1500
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

---@param code_point integer
---@return boolean
local function is_combining(code_point)
  for _, range in ipairs(COMBINING) do
    if code_point >= range[1] and code_point <= range[2] then return true end
  end
  return false
end

---@param code_point integer
---@return boolean
local function is_flag_half(code_point) return code_point >= 0x1F1E6 and code_point <= 0x1F1FF end

---Split text into the pieces that one arrow press passes.
---@param text string
---@return string[]
local function caret_steps(text)
  if not utf8.len(text) then return {} end
  local steps, previous, flag_halves = {}, nil, 0
  for _, code_point in utf8.codes(text) do
    local completes_flag = is_flag_half(code_point) and flag_halves % 2 == 1
    local joins = previous and (is_combining(code_point) or previous == ZERO_WIDTH_JOINER or completes_flag)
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
  local steps = caret_steps(text)
  if motion.is_backward then steps = reversed(steps) end
  return presses_to(steps, motion, count, is_repeat), #steps
end

---@type string|nil file with the text that the newest find has read or is about to
local newest_text

---Empty the primary selection if the text is still there. A password field in Chromium shares its real text.
---@param path string  file with the text; it is removed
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
---@param cb     fun(text: string)  "" at the line edge and in an app that does not share its selection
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
    cb(text:match("^[^\r\n]*"))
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

---Keys that let go of the selection and take the caret to the target, or back to where it was without one.
---@param text      string
---@param motion    CharMotion
---@param count     integer
---@param is_repeat boolean
---@param class     string  of the window
---@return {[1]: string, [2]: string}[]
local function keys_to_target(text, motion, count, is_repeat, class)
  local ahead, back, edge = "RIGHT", "LEFT", "END"
  if motion.is_backward then
    ahead, back, edge = "LEFT", "RIGHT", "HOME"
  end
  -- At the line edge this stays put. An app that does not share its selection drops it, and an arrow could leave the line.
  if text == "" then return { { "", edge } } end

  local presses, to_edge = FindChar.locate(text, motion, count, is_repeat)
  presses = presses or 0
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

---@type CharMotion|nil the motion that still waits for its character, and its count
local asked
local asked_count = 1
---@type CharMotion|nil what ; and , repeat
local last

---A find on its way. Its mode holds the keys, which would act on the selected text.
---@type { holds_mode: boolean, leaves_vim: boolean }|nil
local running

---@param motion    CharMotion
---@param count     integer
---@param is_repeat boolean
local function run(motion, count, is_repeat)
  local active = hl.get_active_window()
  if not active then return Hypr.normal() end
  Submap.enter("F-CHAR")
  local find = { holds_mode = true, leaves_vim = false }
  running = find
  local address, class = active.address, active.class
  local window = "address:" .. address

  local is_selected, is_over = false, false
  ---@param text string
  local function land(text)
    if is_over then return end
    is_over = true
    local focused = hl.get_active_window()
    -- The arrows would move among the files.
    local has_left_field = focused and focused.address == address and not Submap.may_edit()
    if is_selected and not has_left_field then
      for _, key in ipairs(keys_to_target(text, motion, count, is_repeat, class)) do
        Hypr.send(key[1], key[2], window)
      end
    end
    if running == find then running = nil end
    -- Also when the focus has brought another mode since.
    if find.leaves_vim then return exit_vim() end
    if find.holds_mode then Hypr.normal() end
  end

  read_to_line_edge(function()
    is_selected = find.holds_mode and not is_over
    local shortcut = motion.is_backward and SEL.to_bol or SEL.to_eol
    if is_selected then Hypr.send(shortcut[1], shortcut[2], window) end
    return is_selected
  end, land)
  hl.timer(function() land("") end, { timeout = HOLD_TIMEOUT_MS, type = "oneshot" })
end

---Send a find to the vim or shell in a terminal, which knows its own line.
---@param count integer
---@param keys  {[1]: string, [2]: string}[]
local function send_to_terminal(count, keys)
  local burst = {}
  if count > 1 then
    for digit in tostring(count):gmatch("%d") do
      burst[#burst + 1] = { "", digit }
    end
  end
  for _, key in ipairs(keys) do
    burst[#burst + 1] = key
  end
  -- A burst, because a key sent from its own bind loses its key-up, and the terminal then repeats it.
  Hypr.send_burst(burst)
end

---Return a bind action that waits for the character of f, F, t or T.
---@param motion CharMotion
---@return fun()
local function ask(motion)
  return function()
    asked, asked_count = motion, VimCount.get()
    Submap.enter("F-CHAR")
  end
end

---Return a bind action for ; or ,.
---@param is_reverse boolean
---@return fun()
local function again(is_reverse)
  return function()
    local count = VimCount.get()
    if Window.is_terminal() then return send_to_terminal(count, { { "", is_reverse and "COMMA" or "SEMICOLON" } }) end
    if not last then return end
    local motion = { char = last.char, is_till = last.is_till, is_backward = last.is_backward ~= is_reverse }
    run(motion, count, true)
  end
end

-- stylua: ignore start
FindChar.forward       = ask({ is_backward = false, is_till = false })
FindChar.backward      = ask({ is_backward = true,  is_till = false })
FindChar.till_forward  = ask({ is_backward = false, is_till = true })
FindChar.till_backward = ask({ is_backward = true,  is_till = true })
FindChar.next          = again(false)
FindChar.previous      = again(true)
-- stylua: ignore end

---Called from the F-CHAR submap with the typed character and its chord.
---@param char string
---@param mods string
---@param key  string
function FindChar.take(char, mods, key)
  if running or not asked then return end
  last = { char = char, is_backward = asked.is_backward, is_till = asked.is_till }
  asked = nil
  if not Window.is_terminal() then return run(last, asked_count, false) end
  local command = { last.is_backward and "SHIFT" or "", last.is_till and "t" or "f" }
  send_to_terminal(asked_count, { command, { mods, key } })
  Hypr.normal()
end

---Escape or Backspace in F-CHAR.
function FindChar.cancel()
  if running then return end
  asked = nil
  Hypr.normal()
end

---Leave vim mode, but not before a find on its way has let go of the text: the next key would replace it in the app.
function FindChar.exit_vim()
  if not (running and running.holds_mode) then return exit_vim() end
  running.leaves_vim = true
end

---Another mode has taken over, or vim mode is off. A find on its way still puts the caret back.
function FindChar.on_mode_exit()
  if running then running.holds_mode = false end
end

return FindChar
