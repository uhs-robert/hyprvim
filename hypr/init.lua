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

local BURST_SETTLE_MS = 50
-- The callback means the compositor has the keys, not that the app is through them: Qt takes a few ms per selection key,
-- and a register read behind hundreds of them would find the old clipboard.
local LONG_BURST_KEYS, LONG_BURST_MS_PER_KEY = 50, 4
-- For a hyprctl that never calls back.
local BURST_TIMEOUT_MS = 3000

---Collapse what a dropped burst selected, so that nothing typed next replaces it.
--- @param window string|nil  address of the window that has the selection
local function deselect(window)
  if not window then return end
  hl.dispatch(hl.dsp.send_shortcut({ mods = "", key = "LEFT", window = "address:" .. window }))
end

--- Bursts whose callback has not run yet.
--- @type table<table, { submap: string, window: string|nil, on_cancel: fun()|nil, keys_sent: boolean }>
local pending = {}
local is_watching = false

---An operator whose command was dropped must not stay waiting for its motion.
---@param submap string  the mode that sent the burst
local function leave_operator(submap)
  local spec = Submap.registry[submap]
  if spec and spec.operator and Submap.current == submap then Submap.enter("NORMAL") end
end

---@param burst table
local function cancel(burst)
  local info = pending[burst]
  if not info then return end
  pending[burst] = nil
  -- Keys still on their way would select again; their callback deselects then.
  if info.keys_sent then deselect(info.window) end
  if info.on_cancel then return info.on_cancel() end
  -- An operator's register is for this command only.
  require("hyprvim.vim.features.registers").clear_pending()
end

--- Whether the mode that sent a burst is over. Its own sub-modes are part of it, and so are the operators of NORMAL: an
--- `x` still on its way must survive the `d` typed right after it.
---@param from string
---@param to string
---@return boolean
local function has_ended(from, to)
  if to == from or to:find(from .. "-", 1, true) == 1 then return false end
  local spec = Submap.registry[to]
  return not (from == "NORMAL" and spec and spec.operator)
end

--- Cancel what waits for a burst: all of it, or what `is_due` picks.
---@param is_due? fun(info: { submap: string, window: string|nil }): boolean
local function cancel_where(is_due)
  local due = {}
  for burst, info in pairs(pending) do
    if not is_due or is_due(info) then due[#due + 1] = burst end
  end
  for _, burst in ipairs(due) do
    cancel(burst)
  end
end

local function watch()
  if is_watching then return end
  is_watching = true
  hl.on("keybinds.submap", function()
    local current = hl.get_current_submap()
    cancel_where(function(info) return has_ended(info.submap, current) end)
  end)
  hl.on("window.active", function()
    local address = active_address()[1]
    local from
    cancel_where(function(info)
      if info.window == address then return false end
      from = info.submap
      return true
    end)
    if from then leave_operator(from) end
  end)
end

--- Cancel every callback that still waits for its burst.
function Hyprland.cancel_bursts() cancel_where() end

--- Send shortcuts in one hyprctl --batch (single IPC round, no inter-key delay).
--- IPC dispatch escapes the bind handler's input-processing context, avoiding the
--- stuck-key race with the physical key release (LibreOffice autorepeat runaway).
--- The same batch calls back, so `cb` can't run ahead of the keys however late hyprctl is. It is dropped when the mode
--- ends or another window gets the focus before then.
--- @param shortcuts {[1]: string, [2]: string, [3]?: string}[] entries as {mods, key[, window]}
--- @param cb        fun()|nil called shortly after the keys were sent
--- @param on_cancel fun()|nil called instead of `cb` when it is dropped; defaults to forgetting the pending register
function Hyprland.send_burst(shortcuts, cb, on_cancel)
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
  if cb then
    watch()
    local burst = {}
    local info = { submap = hl.get_current_submap(), window = active_address()[1], on_cancel = on_cancel }
    info.keys_sent = false
    pending[burst] = info
    local wait = BURST_SETTLE_MS + (#parts > LONG_BURST_KEYS and #parts * LONG_BURST_MS_PER_KEY or 0)
    local function run()
      info.keys_sent = true
      if not pending[burst] then return #parts > 0 and deselect(info.window) end
      hl.timer(function()
        if not pending[burst] then return end
        pending[burst] = nil
        cb()
      end, { timeout = wait, type = "oneshot" })
    end
    if #parts == 0 then return run() end
    parts[#parts + 1] = "eval " .. Callback.register(run)
    hl.timer(function()
      if info.keys_sent then return end
      cancel(burst)
      leave_operator(info.submap)
    end, { timeout = BURST_TIMEOUT_MS, type = "oneshot" })
  end
  if #parts > 0 then hl.dispatch(hl.dsp.exec_cmd("hyprctl --batch " .. sh_escape(table.concat(parts, " ; ")))) end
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
