-- lib/clipboard.lua
-- Non-blocking clipboard I/O for Hyprland's synchronous Lua context.
-- io.popen("wl-paste"/"wl-copy") blocks the compositor thread; these helpers
-- offload both operations outside the Lua event loop via Hypr.exec.

local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local Utils = require("hyprvim.lib.utils") ---@class HyprVimUtils
local Callback = require("hyprvim.lib.callback") ---@class Callback

local Clipboard = {} ---@class Clipboard

function Clipboard.pre_vim_path() return require("hyprvim.config").state_dir .. "/clipboard_pre_vim" end

-- For a wl-paste that never ends, as when the app does not answer, or a hyprctl that never calls back.
local COMMAND_TIMEOUT_MS = 1000

---Run a shell command, then call `cb` once: when it has ended, or at the time limit.
---@param command string  can set the shell variable `answer` to a Lua value
---@param cb fun(answer: any)  nil when the command sets none or has not ended
local function run_then(command, cb)
  local _, name = Callback.register(cb)
  Hypr.exec(('answer=; %s; hyprctl eval "%s($answer)"'):format(command, name))
  hl.timer(function()
    -- Gone once it has run.
    if _G[name] then _G[name]() end
  end, { timeout = COMMAND_TIMEOUT_MS, type = "oneshot" })
end

---Read a selection after delay_ms (gives the app time to set it first).
---@param flag ""|"--primary "  wl-paste selection flag
---@param delay_ms integer
---@param cb fun(content: string)  receives selection text ("" if empty)
local function read_selection(flag, delay_ms, cb)
  local path = Utils.tmp_path("clip")
  local function finish()
    local f = io.open(path, "r")
    local content = f and (f:read("*a") or "") or ""
    if f then f:close() end
    os.remove(path)
    cb(content)
  end
  hl.timer(
    function() run_then(("wl-paste %s--no-newline 2>/dev/null >'%s'"):format(flag, path), finish) end,
    { timeout = delay_ms, type = "oneshot" }
  )
end

---Write text to a selection; no text empties it. Writes to a tmpfile via io.open (no Wayland call), then
---dispatches wl-copy via Hypr.exec so the compositor thread is never blocked.
---@param flag string  wl-copy flags ("", "--primary " or "--type text/plain ")
---@param text string
---@param unless? string  shell condition that skips the write when it holds
---@param on_set? fun()  called once apps get the text; wl-copy goes to the background only then
local function write_selection(flag, text, unless, on_set)
  local guard = unless and (unless .. " || ") or ""
  local command
  if text == "" then
    command = guard .. "wl-copy " .. flag .. "--clear"
  else
    local path = Utils.tmp_path("clip")
    local f = io.open(path, "w")
    if not f then return on_set and on_set() end
    f:write(text)
    f:close()
    command = guard .. "wl-copy " .. flag .. "<'" .. path .. "'; rm -f '" .. path .. "'"
  end
  if on_set then return run_then(command, on_set) end
  Hypr.exec(command)
end

---Read the clipboard after delay_ms.
---@param delay_ms integer
---@param cb fun(content: string)
function Clipboard.read_async(delay_ms, cb) read_selection("", delay_ms, cb) end

---Read the primary selection after delay_ms.
---@param delay_ms integer
---@param cb fun(content: string)
function Clipboard.read_primary_async(delay_ms, cb) read_selection("--primary ", delay_ms, cb) end

---Write text to the clipboard.
---@param text string
---@param unless? string  shell condition that skips the write when it holds
---@param on_set? fun()  called once apps get the text
---@param is_urgent? boolean  save the 20 ms that wl-copy takes to guess the type of a text
function Clipboard.write(text, unless, on_set, is_urgent)
  -- The bytes of an image are not UTF-8. As text, apps would paste them as garbage.
  local is_known_text = is_urgent and utf8.len(text) ~= nil
  write_selection((#text == 1 or is_known_text) and "--type text/plain " or "", text, unless, on_set)
end

---Write text to the Wayland primary selection.
---@param text string
function Clipboard.write_primary(text) write_selection("--primary ", text) end

---Ask whether the clipboard holds exactly this text.
---@param text string
---@param cb fun(is_same: boolean|nil)  nil when that is unknown, as when the text does not come in time
function Clipboard.holds(text, cb)
  local path = Utils.tmp_path("clip")
  local file = io.open(path, "w")
  if not file then return cb(nil) end
  file:write(text)
  file:close()
  local expected, held = Utils.sh_escape(path), Utils.sh_escape(path .. "-held")
  -- Not a pipe into `cmp`, which would hide that the time limit has stopped wl-paste.
  local command = ("timeout 0.3 wl-paste --type text --no-newline 2>/dev/null >%s; [ $? -eq 124 ] || { cmp -s %s %s && answer=true || answer=false; }; rm -f %s %s"):format(
    held,
    held,
    expected,
    held,
    expected
  )
  run_then(command, cb)
end

-- Bumped to void a save that is still waiting for wl-paste.
local save_generation = 0
-- Whether the newest save is still waiting; its file only appears some time after it starts.
local is_saving = false
-- Callbacks for when the newest save ends, also when it was voided.
local save_waiters = {}

---Save the current clipboard so it can be restored when vim mode exits.
---Called when NORMAL is entered from the reset (non-vim) state, or later with nothing saved, as after NAVIGATE.
function Clipboard.save_pre_vim()
  save_generation = save_generation + 1
  local generation = save_generation
  is_saving = true
  local waiters = {}
  save_waiters = waiters
  read_selection("", 50, function(content)
    if generation == save_generation then
      is_saving = false
      local out = io.open(Clipboard.pre_vim_path(), "w")
      if out then
        out:write(content)
        out:close()
      end
    end
    for _, waiter in ipairs(waiters) do
      -- The one before it can have started the save of the next session.
      Clipboard.after_save(waiter)
    end
  end)
end

---Call `cb` once no save is waiting to read the clipboard.
---@param cb fun()
function Clipboard.after_save(cb)
  if not is_saving then return cb() end
  save_waiters[#save_waiters + 1] = cb
end

---Whether a clipboard is saved for vim exit, or about to be.
---@return boolean
function Clipboard.has_pre_vim()
  if is_saving then return true end
  local f = io.open(Clipboard.pre_vim_path(), "r")
  if f then f:close() end
  return f ~= nil
end

---Forget the saved clipboard, so that vim exit leaves the current one alone.
function Clipboard.drop_pre_vim()
  save_generation = save_generation + 1
  is_saving = false
  os.remove(Clipboard.pre_vim_path())
end

---Restore the clipboard saved by save_pre_vim(). Called on vim exit.
---Files on the clipboard stay: the saved copy is text, and pasting it in a file explorer does nothing.
function Clipboard.restore_pre_vim()
  local f = io.open(Clipboard.pre_vim_path(), "r")
  if not f then return Clipboard.drop_pre_vim() end
  local content = f:read("*a") or ""
  f:close()
  Clipboard.drop_pre_vim()
  if content ~= "" then Clipboard.write(content, "wl-paste --list-types 2>/dev/null | grep -qx text/uri-list") end
end

return Clipboard
