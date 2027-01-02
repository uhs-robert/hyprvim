-- vim/lib/motion/init.lua
-- Execute vim motions with count support and terminal vs GUI routing.

local VimCount = require("hyprvim.vim.lib.count") ---@class VimCount
local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local Window = require("hyprvim.hypr.window") ---@class HyprVimWindow
local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local Callback = require("hyprvim.lib.callback") ---@class Callback
local lm = require("hyprvim.vim.lib.line_motion") ---@class VLineMotion
local sh_escape = require("hyprvim.lib.utils").sh_escape
local sc = require("hyprvim.vim.lib.motion.shortcuts")

--- @class VimMotion
local VimMotion = {}

--- Vim key -> shortcut tables (NORMAL/VISUAL/SELECT), for submaps that dispatch raw.
VimMotion.shortcuts = sc

-- For a raised `max_count`: Hyprland stops an `eval` after 250 ms, which would leave a much longer motion part-way.
local LARGEST_COUNT = 1000

---Send keys from one callback that `hyprctl eval` runs. As a batch, thousands of keys are too long for one argument and
---can arrive cut off. Keys typed before the callback runs are not held off, as with `5j`.
---@param keys Shortcut[]
---@param is_visual? boolean  whether the keys make or extend a selection
---@param on_sent? fun()
---@param is_overtaken? fun(): boolean  whether a key typed since has made these keys wrong
local function send_from_callback(keys, is_visual, on_sent, is_overtaken)
  local command = Hypr.begin_command()
  local call = Callback.register(function()
    -- A selection made after VISUAL was left would be typed over: by the next letter in INSERT or outside vim mode, by
    -- the next edit in NORMAL. Keys that only move go whatever the mode, or an `i` right behind them would lose them.
    local is_selection_stranded = is_visual and (Submap.current == "NORMAL" or Submap.kind(Submap.current) ~= "text")
    if not command.is_in_window() or is_selection_stranded then return end
    if is_overtaken and is_overtaken() then return end
    Hypr.send_all(keys)
    if on_sent then on_sent() end
  end)
  hl.dispatch(hl.dsp.exec_cmd("hyprctl eval " .. sh_escape(call)))
end

---Whether Up or Down in the keys would move the focus from a file explorer's text field to the files.
---@param keys Shortcut[]
---@return boolean
local function leaves_explorer_field(keys)
  if not Submap.is_in_explorer_field() then return false end
  for _, s in ipairs(keys) do
    if s[2] == "UP" or s[2] == "DOWN" then return true end
  end
  return false
end

---Send keys that make or extend a selection, each once. They go after the bind has run, so an `I` or `A` typed right
---behind can come first. They are dropped then.
---@param keys Shortcut[]
---@param is_overtaken? fun(): boolean  another reason to drop them, asked when they are about to go
function VimMotion.send_selection(keys, is_overtaken)
  -- All or none: the Home and End around an Up or Down would still change the selection.
  if leaves_explorer_field(keys) then return end
  send_from_callback(keys, true, nil, is_overtaken)
end

---Split a key string into `{mods, key}` for terminal dispatch.
---TERM_KEYSYMS takes priority (e.g. `{` -> CTRL+UP).
---`"CTRL + r"` -> `"CTRL"`, `"r"`. `"u"` -> `""`, `"u"`.
---@param key string
---@return string mods
---@return string k
local function split_key(key)
  local ts = sc.TERM_KEYSYMS[key]
  if ts then return ts[1], ts[2] end
  local parts = {}
  for p in key:gmatch("[^+]+") do
    parts[#parts + 1] = p:match("^%s*(.-)%s*$")
  end
  if #parts >= 2 then
    local k = table.remove(parts)
    return table.concat(parts, " "), k
  end
  return "", key
end

---Send a raw `{mods, key}` shortcut `n` times.
---@param shortcut {[1]: string, [2]: string}
---@param n        integer|nil  defaults to 1; pass `count.get()` for count support
function VimMotion.send_raw(shortcut, n)
  n = n or 1
  for _ = 1, n do
    Hypr.send(shortcut[1], shortcut[2])
  end
end

---Execute a normal-mode vim motion with count support.
---Terminals receive the raw key so the inner editor handles it natively.
---GUI apps receive the mapped shortcut from NORMAL shortcuts.
---@param key  string  vim motion key, e.g. `"j"`, `"w"`, `"gg"`, `"{"`
---@param opts { count?: integer, force_gui?: boolean, shortcut?: {[1]:string,[2]:string} }|nil
function VimMotion.send(key, opts)
  opts = opts or {}
  local n = opts.count or VimCount.get()
  -- File explorers take Ctrl+Z themselves, also in a text field, and undo the last file operation.
  if key == "u" and Submap.is_in_explorer_field() then return end

  if Window.is_terminal() and not opts.force_gui then
    local tmods, tkey = split_key(key)
    for _ = 1, n do
      hl.dispatch(hl.dsp.send_shortcut({ mods = tmods, key = tkey }))
    end
    return
  end

  local shortcut = opts.shortcut or sc.NORMAL[key]
  if not shortcut then return end

  if type(shortcut[1]) == "table" then
    ---@cast shortcut {[1]:string,[2]:string}[]
    local seq = {}
    for _ = 1, n do
      for _, s in ipairs(shortcut) do
        seq[#seq + 1] = s
      end
    end
    Hypr.send_burst(seq)
  else
    ---@cast shortcut {[1]:string,[2]:string}
    if n == 1 then
      Hypr.send(shortcut[1], shortcut[2])
    else
      local seq = {}
      for _ = 1, n do
        seq[#seq + 1] = shortcut
      end
      Hypr.send_burst(seq)
    end
  end
end

---`gg` and `G`, which with a count go to that line. Arrow keys are all there is to count with, so a line is a row on
---screen. A terminal ignores the count.
---@param key "gg"|"G"  what to send without a count
---@param is_visual? boolean  extend the selection there
function VimMotion.goto_line(key, is_visual)
  local keys_of = is_visual and sc.VISUAL or sc.NORMAL
  local has_count = VimCount.peek() ~= ""
  local n = math.min(VimCount.get(), LARGEST_COUNT)
  if not has_count or Window.is_terminal() then
    -- `gg` leaves the GOTO menu, so its bind must not run again on key-up.
    if not is_visual then return Hypr.tap(keys_of[key][1], keys_of[key][2]) end
    lm.note_document_edge(key)
    return VimMotion.send_raw(keys_of[key])
  end

  local keys = { keys_of.gg }
  -- A one-line field of a file explorer takes no Down: it would move the focus to the files.
  if not Submap.is_in_explorer_field() then
    for _ = 2, n do
      keys[#keys + 1] = keys_of.j
    end
    -- Down keeps the column, or ends a line that is shorter than the first one.
    if not is_visual then keys[#keys + 1] = keys_of["0"] end
  end
  send_from_callback(keys, is_visual, is_visual and function()
    -- The row can be on either side of the one where the selection began.
    lm.note_down()
    lm.note_up()
  end or nil)
end

---`ge`, [count] times.
---@param is_visual? boolean  extend the selection
function VimMotion.prev_word_end(is_visual)
  local one_ge = (is_visual and sc.VISUAL or sc.NORMAL).ge
  ---@cast one_ge Shortcut[]
  local n = math.min(VimCount.get(), LARGEST_COUNT)
  if n == 1 then
    if is_visual then lm.note_up() end
    return (is_visual and VimMotion.send_selection or VimMotion.send_sequence)(one_ge)
  end

  local keys = {}
  for _ = 1, n do
    for _, s in ipairs(one_ge) do
      keys[#keys + 1] = s
    end
  end
  send_from_callback(keys, is_visual, is_visual and lm.note_up or nil)
end

---Execute a visual-mode vim motion, always GUI (selection shortcuts never go to terminal).
---@param key string  vim motion key, e.g. `"h"`, `"w"`, `"H"` (= Shift+h binding)
---@param n   integer|nil  defaults to current count
function VimMotion.send_visual(key, n)
  n = n or VimCount.get()
  local shortcut = sc.VISUAL[key]
  if not shortcut then return end
  if type(shortcut[1]) == "table" then
    ---@cast shortcut {[1]:string,[2]:string}[]
    local seq = {}
    for _ = 1, n do
      for _, s in ipairs(shortcut) do
        seq[#seq + 1] = s
      end
    end
    VimMotion.send_selection(seq)
  else
    ---@cast shortcut {[1]:string,[2]:string}
    if n == 1 then
      Hypr.send(shortcut[1], shortcut[2])
    else
      local seq = {}
      for _ = 1, n do
        seq[#seq + 1] = shortcut
      end
      VimMotion.send_selection(seq)
    end
  end
end

---Send a GUI shortcut `n` times, bypassing terminal routing.
---@param mods string
---@param key  string
---@param n    integer|nil
function VimMotion.send_gui(mods, key, n)
  n = n or VimCount.get()
  for _ = 1, n do
    Hypr.send(mods, key)
  end
end

---Send multiple `{mods, key}` pairs in order, each exactly once.
---@param shortcuts {[1]: string, [2]: string}[]
function VimMotion.send_sequence(shortcuts) Hypr.send_burst(shortcuts) end

---Keys that select a text object. A count extends it forward: 3iw ~ word + next 2 words.
---@param object {[1]: string, [2]: string}[]
---@param next_object {[1]: string, [2]: string}
---@return {[1]: string, [2]: string}[]
function VimMotion.object_keys(object, next_object)
  local keys = { table.unpack(object) }
  for _ = 2, VimCount.get() do
    keys[#keys + 1] = next_object
  end
  return keys
end

---Return a bind action that sends a visual-mode motion key (always GUI, extends selection).
---@param key string
---@return fun()
function VimMotion.action_visual(key)
  return function() VimMotion.send_visual(key) end
end

---Return a bind action that sends a single vim motion key with count support.
---@param key  string
---@param opts { clear_count?: boolean }|nil
---@return fun()
function VimMotion.action(key, opts)
  return function()
    if opts and opts.clear_count then VimCount.clear() end
    VimMotion.send(key)
  end
end

---Return a bind action that sends keys which extend the selection.
---@param keys Shortcut[]
---@return fun()
function VimMotion.action_selection(keys)
  return function() VimMotion.send_selection(keys) end
end

return VimMotion
