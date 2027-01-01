-- vim/features/surround.lua
-- `ys`, `yss`, `S` and `gs`: put text between delimiters, by the rules of the vim-surround plugin.

local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local Clipboard = require("hyprvim.lib.clipboard") ---@class Clipboard
local FindChar = require("hyprvim.vim.features.find_char") ---@class FindChar
local Prompt = require("hyprvim.lib.prompt") ---@class Prompt
local Registers = require("hyprvim.vim.features.registers") ---@class Registers
local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local VimCount = require("hyprvim.vim.lib.count") ---@class VimCount
local VisualEdit = require("hyprvim.vim.features.visual") ---@class VisualEdit
local VimMotion = require("hyprvim.vim.lib.motion") ---@class VimMotion
local Window = require("hyprvim.hypr.window") ---@class HyprVimWindow
local SEL = VimMotion.shortcuts.SELECT

--- @class Surround
local Surround = {}

---Mode that takes the delimiter.
Surround.CHAR_MODE = "SURROUND-CHAR"

-- ── Text rules ────────────────────────────────────────────────────────────────
-- These send no keys and read no state.

---@class Delimiters
---@field open  string
---@field close string

---How the delimiters go around the text.
---@alias SurroundExtent
---| "motion"     blanks at the ends stay outside
---| "selection"  the text as it is
---| "lines"      the delimiters get lines of their own

---@type table<string, Delimiters>
local BRACKETS = {
  ["("] = { open = "( ", close = " )" },
  [")"] = { open = "(", close = ")" },
  ["["] = { open = "[ ", close = " ]" },
  ["]"] = { open = "[", close = "]" },
  ["{"] = { open = "{ ", close = " }" },
  ["}"] = { open = "{", close = "}" },
  [">"] = { open = "<", close = ">" },
}
BRACKETS.b, BRACKETS.r, BRACKETS.B, BRACKETS.a = BRACKETS[")"], BRACKETS["]"], BRACKETS["}"], BRACKETS[">"]

---@param char string
---@return Delimiters|nil  nil when the character is no delimiter
function Surround.delimiters(char)
  if BRACKETS[char] then return BRACKETS[char] end
  return char:find("^[%p%d]$") and { open = char, close = char } or nil
end

---@param input string  what follows the `<`
---@return Delimiters|nil  nil when there is no tag in it
function Surround.tag_delimiters(input)
  local tag = input:gsub(">+$", "")
  if not tag:find("[^%s/]") then return nil end
  local self_closing = tag:match("^(.*)/$")
  if self_closing then return { open = "<" .. self_closing .. " />", close = "" } end
  return { open = "<" .. tag .. ">", close = "</" .. tag:match("^%S*") .. ">" }
end

---@param name string
---@param has_spaces boolean  put a space inside each parenthesis
---@return Delimiters
function Surround.function_delimiters(name, has_spaces)
  local space = has_spaces and " " or ""
  return { open = name:gsub("%($", "") .. "(" .. space, close = space .. ")" }
end

---Put the delimiters on lines of their own, with the indent of the first line, and indent the text by a tab.
---@param lines string
---@param delimiters Delimiters
---@return string
local function wrap_lines(lines, delimiters)
  local indent = lines:match("^[ \t]*")
  local open = indent .. delimiters.open:gsub(" +$", "")
  local close = indent .. delimiters.close:gsub("^ +", "")
  -- It can lead to a line that is not selected, which the closing delimiter must not join.
  local break_at_end = lines:match("\n$") or ""
  local body = lines:sub(1, #lines - #break_at_end) .. "\n"
  local starts_empty, ends_empty = body:sub(1, 1) == "\n", body:find("\n[ \t]*\n$") ~= nil
  -- As in the plugin, an empty first or last line gets the delimiter, and after an empty first line nothing is indented.
  if ends_empty then body = body:sub(1, -2) end
  if not starts_empty then body = "\n" .. body:gsub("[^\n]*\n", "\t%0"):gsub("[^\n]+$", "\t%0") end
  -- After a self-closing tag.
  if close == "" then body = body:gsub("\n$", "") end
  return open .. body .. close .. break_at_end
end

---@param text string
---@param delimiters Delimiters
---@param extent SurroundExtent
---@return string|nil wrapped  nil when there is nothing to wrap
---@return string from_open  the part of `wrapped` from the opening delimiter on
---@return string left_out  the end of `text` that `wrapped` does not replace
function Surround.wrap(text, delimiters, extent)
  if extent == "lines" then
    local wrapped = wrap_lines(text, delimiters)
    return wrapped, wrapped, ""
  end
  local before, after = "", ""
  if extent == "motion" then
    before = text:match("^%s*")
    local inner = text:match("^%s*(.*%S)")
    if not inner then return nil, "", "" end
    after = text:sub(#before + #inner + 1)
    text = inner
  end
  local from_open = delimiters.open .. text .. delimiters.close
  return before .. from_open, from_open, after
end

-- ── Keys ──────────────────────────────────────────────────────────────────────

---@class SurroundRequest
---@field address string  of the window it was typed in
---@field extent SurroundExtent
---@field selecting_keys? Shortcut[]  nil when the text is selected already

---The one that waits for its delimiter.
---@type SurroundRequest|nil
local asked

---Wait for the delimiter.
---@param extent SurroundExtent
---@param selecting_keys? Shortcut[]
function Surround.ask(extent, selecting_keys)
  VimCount.clear()
  -- A surround uses none, and the next command would take it if this one ends behind the popup.
  Registers.clear_pending()
  local window = hl.get_active_window()
  if not window then return Hypr.normal() end
  asked = { address = window.address, extent = extent, selecting_keys = selecting_keys }
  Submap.enter(Surround.CHAR_MODE)
end

function Surround.ask_for_word() Surround.ask("motion", VimMotion.object_keys(SEL.inner_word, SEL.next_word)) end
function Surround.ask_for_selection() Surround.ask("selection") end
function Surround.ask_for_lines() Surround.ask("lines") end

---Go back to NORMAL and leave the text as it is.
---@param request SurroundRequest|nil
local function give_up(request)
  Registers.clear_pending()
  if request and not request.selecting_keys then VimMotion.send_sequence(SEL.deselect) end
  Hypr.normal()
end

---Arrow presses from the end of the pasted text back to the opening delimiter.
---@param from_open string
---@return Shortcut[]  none for text over several lines, where the cursor stays behind the closing delimiter
local function keys_to_open(from_open)
  local keys = {}
  if from_open:find("[\r\n]") or FindChar.has_unsure_steps(from_open) then return keys end
  for _ = 1, #FindChar.caret_steps(from_open) do
    keys[#keys + 1] = { "", "LEFT" }
  end
  return keys
end

---@param request SurroundRequest
---@param delimiters Delimiters
---@param expected? string  the selection as it was before the prompt
local function surround(request, delimiters, expected)
  local from_open = ""
  VisualEdit.transform_selection({
    -- The worst that can come of a wrong "nothing is selected" is that nothing happens.
    has_moved = false,
    needs_selection = true,
    keeps_clipboard = true,
    transform = function(selected)
      local is_other_text = expected ~= nil and selected ~= expected
      if not selected or is_other_text then return nil end
      local wrapped, left_out
      wrapped, from_open, left_out = Surround.wrap(selected, delimiters, request.extent)
      -- There the arrows can move the other way, and the paste would replace the text behind the blanks.
      if left_out ~= "" and selected:find(VisualEdit.RIGHT_TO_LEFT) then return nil end
      -- Not pasted back with the rest: Writer drops a line break at the end of a pasted text.
      local shrinking_keys = {}
      for _ = 1, #left_out do
        shrinking_keys[#shrinking_keys + 1] = SEL.prev_char
      end
      return wrapped, shrinking_keys
    end,
    keys_after = function() return keys_to_open(from_open) end,
  }, request.selecting_keys)
end

local FOCUS_POLL_MS, FOCUS_POLLS = 20, 25

---Wait for the window to have the focus again after the prompt. It gets it a moment after the answer.
---@param request SurroundRequest
---@param cb fun()
---@param polls? integer
local function once_focused(request, cb, polls)
  polls = polls or FOCUS_POLLS
  -- Another mode was entered meanwhile.
  if not Submap.is_suspended() then return end
  local window = hl.get_active_window()
  if window and window.address == request.address and not Submap.is_held() then return cb() end
  if polls == 0 then
    local is_in_other_window = window and window.address ~= request.address
    -- No mode was on there while the popup was open, so the user can be typing text.
    if is_in_other_window then
      -- It would be put back now, over anything copied there.
      Clipboard.drop_pre_vim()
      return require("hyprvim.vim.focus").leave_vim()
    end
    return Hypr.normal()
  end
  hl.timer(function() once_focused(request, cb, polls - 1) end, { timeout = FOCUS_POLL_MS, type = "oneshot" })
end

---@class DelimiterPrompt
---@field label string
---@field options table  see `Prompt.async`
---@field delimiters fun(input: string): Delimiters|nil

---@type DelimiterPrompt
local TAG_PROMPT = {
  label = "<",
  options = { wm_class = "hyprvim-surround", submit_char = ">" },
  delimiters = Surround.tag_delimiters,
}

---@param has_spaces boolean
---@return DelimiterPrompt
local function function_prompt(has_spaces)
  return {
    label = "function: ",
    -- A class of its own keeps the names out of the history of the tags.
    options = { wm_class = "hyprvim-function" },
    delimiters = function(name) return Surround.function_delimiters(name, has_spaces) end,
  }
end

---The delimiters that take more than one character.
---@type table<string, DelimiterPrompt>
local PROMPTS = { t = TAG_PROMPT, ["<"] = TAG_PROMPT, f = function_prompt(false), F = function_prompt(true) }

---@param request SurroundRequest
---@param prompt DelimiterPrompt
---@param selected? string
local function open_prompt(request, prompt, selected)
  Hypr.normal()
  Hypr.suspend_vim()
  -- No mode is on until the popup has the focus, and keys typed in that time reach the app. The other prompts wait as long.
  hl.timer(function()
    Prompt.async(prompt.label, prompt.options, function(input)
      once_focused(request, function()
        local delimiters = input and prompt.delimiters(input)
        if not delimiters then return give_up(request) end
        surround(request, delimiters, selected)
      end)
    end)
  end, { timeout = 20, type = "oneshot" })
end

---@param request SurroundRequest
---@param prompt DelimiterPrompt
local function ask_in_prompt(request, prompt)
  if request.selecting_keys then return open_prompt(request, prompt) end
  -- Some apps drop the selection when the prompt takes the focus, so it is read before and compared after.
  VisualEdit.take_selection(false, function(selected)
    if not selected then return give_up() end
    open_prompt(request, prompt, selected)
  end)
end

---Called from the mode that takes the delimiter.
---@param char string
function Surround.take(char)
  local request = asked
  asked = nil
  if not request then return end
  -- Only now, or the delimiter would run as a command there.
  local window = hl.get_active_window()
  if not window or window.address ~= request.address then return give_up() end
  if Window.is_terminal() or Submap.is_in_explorer_field() then return give_up(request) end
  if PROMPTS[char] then return ask_in_prompt(request, PROMPTS[char]) end
  local delimiters = Surround.delimiters(char)
  if not delimiters then return give_up(request) end
  surround(request, delimiters)
end

---Escape or Backspace before the delimiter.
function Surround.cancel() give_up(asked) end

function Surround.on_mode_exit() asked = nil end

return Surround
