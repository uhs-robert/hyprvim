local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local Callback = require("hyprvim.lib.callback") ---@class Callback
local sh_escape = require("hyprvim.lib.utils").sh_escape
local Config = require("hyprvim.config") ---@class HyprVimConfigModule

local DEFAULT_DELAY_MS = 20

--- Hand a close to the configured close_handler; false when none is set.
--- @param addresses string[]
--- @param kill boolean
--- @return boolean
local function handle_close(addresses, kill)
  local handler = Config.close_handler
  if not handler then return false end
  if #addresses > 0 then handler(addresses, kill) end
  return true
end

--- @return string[]
local function active_address()
  local win = hl.get_active_window()
  return win and { win.address } or {}
end

---Whether a shortcut would leave the text field it is meant for. In a one-line field of a file explorer Up and Down move
---the focus to the files, and the next edit would act on those.
---@param key string
---@return boolean
local function leaves_field(key)
  local name = key:upper()
  if name ~= "UP" and name ~= "DOWN" then return false end
  return Submap.kind(Submap.current) == "text" and Submap.is_in_explorer_field()
end

---Drop a whole sequence when one of its keys would leave the field: the rest of it would still move the caret or change
---the selection.
---@param shortcuts {[1]: string, [2]: string, [3]?: string}[]
---@return {[1]: string, [2]: string, [3]?: string}[]
local function unless_leaves_field(shortcuts)
  for _, s in ipairs(shortcuts) do
    if leaves_field(s[2]) then return {} end
  end
  return shortcuts
end

--- @class HyprVimHyprland
local Hyprland = {}

--- @param mods string modifier string ("CTRL", "CTRL SHIFT", "" for none)
--- @param key string key name ("RIGHT", "HOME", "c", etc.)
--- @param window? string target window (default: activewindow)
function Hyprland.send(mods, key, window)
  if leaves_field(key) then return end
  hl.dispatch(hl.dsp.send_shortcut({ mods = mods, key = key, window = window or "activewindow" }))
end

---Press a key and let it go at once. For a bind that also changes the mode: after `send`, Hyprland runs the whole bind a
---second time when its key comes up, and that run would take the mode back from the keys typed in between.
---@param mods string
---@param key string
function Hyprland.tap(mods, key)
  if leaves_field(key) then return end
  for _, state in ipairs({ "down", "up" }) do
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = state, window = "activewindow" }))
  end
end

--- @param shortcuts {[1]: string, [2]: string, [3]?: string}[] entries as {mods, key[, window]}
function Hyprland.send_all(shortcuts)
  for _, s in ipairs(shortcuts) do
    Hyprland.send(s[1], s[2], s[3])
  end
end

--- Send shortcuts sequentially via chained hyprctl eval + sleep (avoids double-send from hl.timer).
--- @param shortcuts {[1]: string, [2]: string, [3]?: string}[]
--- @param delay_ms  integer|nil  ms between each key (default 20)
--- @param cb        fun()|nil    called ~delay_ms after last key fires
function Hyprland.send_batch(shortcuts, delay_ms, cb)
  shortcuts = unless_leaves_field(shortcuts)
  local delay = (delay_ms or DEFAULT_DELAY_MS) / 1000
  local parts = {}
  for _, s in ipairs(shortcuts) do
    parts[#parts + 1] = string.format(
      "hyprctl dispatch 'hl.dsp.send_shortcut({mods=[[%s]],key=[[%s]],window=[[%s]]})'",
      s[1] or "",
      s[2],
      s[3] or "activewindow"
    )
  end
  local cmd = table.concat(parts, string.format(" && sleep %.3f && ", delay))
  if #parts > 0 then hl.dispatch(hl.dsp.exec_cmd(cmd)) end
  if cb then hl.timer(cb, { timeout = (delay_ms or DEFAULT_DELAY_MS) * #shortcuts, type = "oneshot" }) end
end

-- Qt takes a few ms per selection key, so the cut behind hundreds of them is late on the clipboard.
local LONG_BURST_KEYS, LONG_BURST_MS_PER_KEY = 50, 4
-- For a hyprctl that never calls back.
local BURST_TIMEOUT_MS = 3000

---Collapse what a dropped command selected, so that nothing typed next replaces it.
---@param window string|nil  address of the window that has the selection
local function deselect(window)
  if not window then return end
  hl.dispatch(hl.dsp.send_shortcut({ mods = "", key = "LEFT", window = "address:" .. window }))
end

-- Bursts with a callback that has not run yet.
local bursts_under_way = 0

---Whether keys are on their way after which a command will cut or copy.
---@return boolean
function Hyprland.is_burst_under_way() return bursts_under_way > 0 end

-- How often NORMAL began by the user's hand, as with Escape. Tells the DELETE of a finished `dd` from one started since.
local user_normals = 0
local is_returning = false

--- Called whenever NORMAL begins.
function Hyprland.note_normal()
  if not is_returning then user_normals = user_normals + 1 end
end

--- A command that finishes on timers, tied to the mode and window it began in.
--- @class HyprVimPendingCommand
--- @field extra_read_ms integer  added to the clipboard read, for an app still busy with a long selection
--- @field is_current    fun(): boolean  whether its mode is still on and it has not finished
--- @field end_mode?     string  mode to enter at the end, whatever the command asks for
--- @field register?     string  the register it was typed with, once a cancel has put it aside; until then it is the pending one
--- @field is_in_window  fun(): boolean  whether its window still has the focus
--- @field finish        fun(mode: string)  enter its end mode once, unless the user has moved on
--- @field drop          fun()  give up before the edit; an operator does not stay waiting

--- @param extra_read_ms? integer
--- @return HyprVimPendingCommand
function Hyprland.begin_command(extra_read_ms)
  local mode, normals, window = Submap.current, user_normals, active_address()[1]
  local command = { extra_read_ms = extra_read_ms or 0 }

  local function is_current() return Submap.current == mode and user_normals == normals end

  function command.is_in_window() return active_address()[1] == window end

  local is_finished = false
  function command.is_current() return is_current() and not is_finished end

  function command.finish(end_mode)
    if is_finished or not is_current() then return end
    is_finished = true
    is_returning = true
    Submap.enter(command.end_mode or end_mode)
    is_returning = false
  end

  function command.drop()
    if not is_current() then return end
    require("hyprvim.vim.features.registers").clear_pending()
    local spec = Submap.registry[mode]
    if spec and spec.operator then command.finish("NORMAL") end
  end

  return command
end

-- The last command that held the keys while it waited for the clipboard.
local held_command ---@type HyprVimPendingCommand|nil

--- Escape typed behind a complete command that still waits: the command runs, as in vim, and ends in NORMAL. The mode
--- stays on until then, or the next keys would go first and the command would act on the wrong text.
--- @return boolean  false when no command waits
function Hyprland.escape_held_command()
  if not held_command or not held_command.is_current() then return false end
  held_command.end_mode = "NORMAL"
  return true
end

-- The last complete command that may still have to enter its end mode.
local finishing_command ---@type HyprVimPendingCommand|nil

---Whether a complete command, such as `cw`, has yet to leave the menu it was typed in. The next key was typed for the mode
---it leads to.
---@return boolean
function Hyprland.is_command_finishing() return finishing_command ~= nil and finishing_command.is_current() end

-- Commands whose callback, which reads the pending register, has not run yet. Oldest first.
local unread_commands = {} ---@type HyprVimPendingCommand[]

---@param command HyprVimPendingCommand
local function forget_unread(command)
  for i, unread in ipairs(unread_commands) do
    if unread == command then return table.remove(unread_commands, i) end
  end
end

---Leave the pending register to the oldest command that has yet to read it. It was typed for that one.
---@param register string
function Hyprland.put_register_aside(register)
  for _, command in ipairs(unread_commands) do
    if not command.register then
      command.register, register = register, '"'
    end
  end
end

--- Send shortcuts in one hyprctl --batch (single IPC round, no inter-key delay).
--- IPC dispatch escapes the bind handler's input-processing context, avoiding the
--- stuck-key race with the physical key release (LibreOffice autorepeat runaway).
--- The same batch calls back, so `cb` can't run ahead of the keys however late hyprctl is. With no keys, `cb` still gets
--- out of the bind handler: Hyprland runs a handler that sends keys again on key-up, to release them.
--- @param shortcuts {[1]: string, [2]: string, [3]?: string}[] entries as {mods, key[, window]}
--- @param cb      fun(command: HyprVimPendingCommand)|nil called right after the keys were sent
--- @param on_drop fun()|nil called instead of `cb` when hyprctl fails or the focus moved; defaults to `command.drop`
function Hyprland.send_burst(shortcuts, cb, on_drop)
  shortcuts = unless_leaves_field(shortcuts)
  local parts = {}
  for _, s in ipairs(shortcuts) do
    parts[#parts + 1] = string.format(
      "dispatch hl.dsp.send_shortcut({mods=[[%s]],key=[[%s]],window=[[%s]]})",
      s[1] or "",
      s[2],
      s[3] or "activewindow"
    )
  end
  local function send() hl.dispatch(hl.dsp.exec_cmd("hyprctl --batch " .. sh_escape(table.concat(parts, " ; ")))) end
  if not cb then
    if #parts > 0 then send() end
    return
  end

  local Registers = require("hyprvim.vim.features.registers")
  local is_in_mode = Submap.registry[Submap.current] ~= nil and not Submap.is_suspended()
  -- The next key would go first, or run in the operator as well: the `w` of `ddw` would delete once more.
  local holds_keys = is_in_mode and Registers.must_wait_for_paste()
  if holds_keys then Submap.enter(Registers.WAIT_MODE) end

  local command = Hyprland.begin_command(#parts > LONG_BURST_KEYS and #parts * LONG_BURST_MS_PER_KEY or 0)
  if holds_keys then held_command = command end
  finishing_command = command
  unread_commands[#unread_commands + 1] = command
  -- A command that fails never leaves its menu, where unknown keys have to cancel again.
  hl.timer(function()
    if finishing_command == command then finishing_command = nil end
  end, { timeout = BURST_TIMEOUT_MS, type = "oneshot" })
  local drop = on_drop or command.drop
  local has_keys = #parts > 0
  local keys_sent, is_timed_out = false, false
  local function note_end()
    if not is_timed_out then bursts_under_way = bursts_under_way - 1 end
  end
  -- The app handles its keys in order, so whatever `cb` sends needs no wait for the selection.
  local function run()
    note_end()
    forget_unread(command)
    keys_sent = true
    if command.is_in_window() and not is_timed_out then return cb(command) end
    -- The keys went to whichever window has the focus now, not when the user typed the command.
    if has_keys then deselect(active_address()[1]) end
    if not is_timed_out then drop() end
  end
  -- `cb` may cut or copy, which would hide the last cut from its register.
  Registers.settle(function()
    local is_cancelled = holds_keys and not command.is_current()
    if is_cancelled then return forget_unread(command) end
    parts[#parts + 1] = "eval " .. Callback.register(run)
    bursts_under_way = bursts_under_way + 1
    send()
    hl.timer(function()
      if keys_sent then return end
      note_end()
      forget_unread(command)
      is_timed_out = true
      drop()
    end, { timeout = BURST_TIMEOUT_MS, type = "oneshot" })
  end)
end

--- @param name string submap name
function Hyprland.switch_mode(name) Submap.enter(name) end

--- Return to NORMAL mode.
function Hyprland.normal() Submap.enter("NORMAL") end

--- Temporarily suspend vim mode for a prompt; preserves submap state so it can be restored.
function Hyprland.suspend_vim() Submap.reset({ is_temporary = true }) end

--- Focus a specific window by its hex address.
---@param addr string  hex window address (e.g. "0x1234abcd")
function Hyprland.focus_window(addr) hl.dispatch(hl.dsp.focus({ window = "address:" .. addr })) end

--- Close the active window gracefully.
function Hyprland.close_window()
  if handle_close(active_address(), false) then return end
  hl.dispatch(hl.dsp.window.close())
end

--- Force-kill the active window.
function Hyprland.kill_window()
  if handle_close(active_address(), true) then return end
  hl.dispatch(hl.dsp.window.kill())
end

--- Close or kill the given windows, each targeted by address.
--- @param addresses string[]  window addresses (e.g. "0x1234abcd"); blanks are skipped
--- @param kill      boolean    true -> kill (SIGKILL), false -> graceful close
function Hyprland.close_windows(addresses, kill)
  local targets = {}
  for _, addr in ipairs(addresses) do
    if addr and addr ~= "" then targets[#targets + 1] = addr end
  end
  if handle_close(targets, kill == true) then return end
  local action = kill and hl.dsp.window.kill or hl.dsp.window.close
  for _, addr in ipairs(targets) do
    hl.dispatch(action({ window = "address:" .. addr }))
  end
end

--- Toggle floating on the active window.
function Hyprland.toggle_floating() hl.dispatch(hl.dsp.window.float()) end

--- Toggle fullscreen (mode 1 = maximize).
function Hyprland.toggle_fullscreen() hl.dispatch(hl.dsp.window.fullscreen(1)) end

--- Toggle pin (show on all workspaces).
function Hyprland.toggle_pin() hl.dispatch(hl.dsp.window.pin()) end

--- Toggle pseudo-tiling.
function Hyprland.toggle_pseudo() hl.dispatch(hl.dsp.window.pseudo()) end

--- Center the active floating window.
function Hyprland.center_window() hl.dispatch(hl.dsp.window.center()) end

---Set one window property, on `window` when given and the focused window otherwise.
---@param prop string
---@param value string|number
---@param window string|nil  window selector, e.g. "address:0x1234"
local function set_prop(prop, value, window)
  hl.dispatch(hl.dsp.window.set_prop({ prop = prop, value = tostring(value), window = window }))
end

--- @param active number active opacity 0.0–1.0
--- @param inactive number|nil inactive opacity; omit to leave unchanged
--- @param fullscreen number|nil fullscreen opacity; omit to leave unchanged
--- @param window string|nil window selector; omit for the focused window
function Hyprland.set_opacity(active, inactive, fullscreen, window)
  set_prop("opacity", active, window)
  set_prop("opacity_override", 1, window)
  if inactive then
    set_prop("opacity_inactive", inactive, window)
    set_prop("opacity_inactive_override", 1, window)
  end
  if fullscreen then
    set_prop("opacity_fullscreen", fullscreen, window)
    set_prop("opacity_fullscreen_override", 1, window)
  end
end

--- @param v number
--- @param window string|nil
function Hyprland.set_active_opacity(v, window)
  set_prop("opacity", v, window)
  set_prop("opacity_override", 1, window)
end

--- @param v number
--- @param window string|nil
function Hyprland.set_inactive_opacity(v, window)
  set_prop("opacity_inactive", v, window)
  set_prop("opacity_inactive_override", 1, window)
end

--- @param v number
--- @param window string|nil
function Hyprland.set_fullscreen_opacity(v, window)
  set_prop("opacity_fullscreen", v, window)
  set_prop("opacity_fullscreen_override", 1, window)
end

--- Reset opacity to window-rule defaults (removes any setprop override).
--- @param window string|nil
function Hyprland.reset_opacity(window)
  for _, prop in ipairs({ "opacity", "opacity_inactive", "opacity_fullscreen" }) do
    set_prop(prop, 1, window)
    set_prop(prop .. "_override", 0, window)
  end
end

local _nodim = {} -- address -> bool, tracks no_dim state per window

function Hyprland.toggle_dim()
  local win = hl.get_active_window()
  if not win then return end
  _nodim[win.address] = not _nodim[win.address]
  hl.dispatch(hl.dsp.window.set_prop({ prop = "no_dim", value = _nodim[win.address] and "1" or "0" }))
end

--- @param delta integer +1 or -1
function Hyprland.workspace_rel(delta)
  hl.dispatch(hl.dsp.focus({ workspace = "e" .. (delta >= 0 and "+" or "") .. tostring(delta) }))
end

--- @param n integer|string workspace number or selector (e.g. "name:Web", "empty", "e+1")
function Hyprland.focus_workspace(n) hl.dispatch(hl.dsp.focus({ workspace = n })) end

--- @param n integer|string workspace number or selector
function Hyprland.move_to_workspace(n) hl.dispatch(hl.dsp.window.move({ workspace = n })) end

---@type table<string, integer>
local NOTIFY_ICONS = {
  warning = 0,
  info = 1,
  hint = 2,
  error = 3,
  confused = 4,
  ok = 5,
}

---@param msg     string
---@param icon    string|nil   `"warning"`, `"info"`, `"hint"`, `"error"`, `"confused"`, `"ok"` (default `"info"`)
---@param time_ms integer|nil  display duration in ms (default 3000)
---@param color   string|nil   hex color e.g. `"rgb(ff0000)"` (default `"0"` = icon default)
function Hyprland.notify(msg, icon, time_ms, color)
  local icon_id = NOTIFY_ICONS[icon or "info"] or NOTIFY_ICONS.info
  time_ms = time_ms or 3000
  color = color or "0"
  hl.dispatch(
    hl.dsp.exec_cmd(string.format("hyprctl notify %d %d %s %s", icon_id, time_ms, color, sh_escape("HyprVim: " .. msg)))
  )
end

--- Reload Hyprland config.
function Hyprland.reload() hl.dispatch(hl.dsp.exec_cmd("hyprctl reload")) end

--- @param cmd string
function Hyprland.exec(cmd) hl.dispatch(hl.dsp.exec_cmd(cmd)) end

--- Run cmd, then dispatch a Lua expr via hyprctl once it exits.
--- Acts as shell --block: awaits the shell command before dispatching.
--- @param cmd string            Shell command to run
--- @param dispatch_expr string  hl.dsp.* Lua expression, e.g. 'hl.dsp.submap("Cursor")'
--- @return fun()
function Hyprland.cmd_then_dispatch(cmd, dispatch_expr)
  return function() hl.dispatch(hl.dsp.exec_cmd(cmd .. " ; hyprctl dispatch '" .. dispatch_expr .. "'")) end
end

return Hyprland
