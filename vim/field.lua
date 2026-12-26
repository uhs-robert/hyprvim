-- vim/field.lua
-- Knows whether a text field has the focus, from the reports of a helper program (scripts/hyprvim-field-watch).

local Config = require("hyprvim.config") ---@class HyprVimConfigModule
local Utils = require("hyprvim.lib.utils") ---@class HyprVimUtils
local Bind = require("hyprvim.lib.bind") ---@class HyprVimBindLib
local sh_escape = Utils.sh_escape

--- @class VimField
--- @field has_focus boolean  true while a text field has the focus; false too when that is unknown
local Field = { has_focus = false }

-- Per Hyprland instance, because a nested one shares the runtime directory.
local instance_dir = Config.state_dir .. "/field-watch/" .. (os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or "unknown")
local owner_file = instance_dir .. "/owner"

---Names the helper whose reports count; nil while none should run.
---@type string|nil
local token = nil

---Run of the latest accepted report. It grows when a helper is replaced after a crash.
local last_run = 0

---Called by the helper through `hyprctl eval`. Drops what an earlier helper still had on its way when it ended. Reports of
---one helper cannot overtake each other: it waits for each call, and Hyprland drops a call that timed out.
---@param from string  token of the helper that reports
---@param run integer
---@param has_focus boolean
local function on_report(from, run, has_focus)
  if from ~= token or run < last_run then return end
  last_run = run
  Field.has_focus = has_focus
end

---@param problem string
local function warn(problem)
  if not (Config.notifications.all or Config.notifications.warnings) then return end
  hl.notification.create({ text = "HyprVim: " .. problem, icon = "warning", timeout = 15000 })
end

---Stop the helper. It watches the owner file and ends when that no longer names it.
local function stop_helper()
  token = nil
  Field.has_focus = false
  os.remove(owner_file)
end

---Start a helper in place of any earlier one.
local function start_helper()
  Field.has_focus = false
  last_run = 0
  token = string.format("%d-%d", os.time(), math.random(0, 2 ^ 31 - 1))
  os.execute("mkdir -p -m 700 " .. sh_escape(instance_dir))
  Utils.write_file(owner_file, token)
  if Utils.read_file(owner_file) ~= token then
    token = nil
    return warn("auto_insert is off: could not write " .. owner_file)
  end
  local script = sh_escape(Config.install_dir .. "/scripts/hyprvim-field-watch")
  -- Not os.execute: exec_cmd points the helper at the display of this Hyprland, also when it runs inside another one.
  hl.dispatch(hl.dsp.exec_cmd(script .. " run " .. sh_escape(instance_dir) .. " " .. token))
end

---Run the helper while `auto_insert` is on.
function Field.start()
  if not Config.auto_insert then return end
  -- Older versions have no `config.unload`, and without it a reload could not stop the helper.
  if not Bind.is_hyprland_57 then return warn("auto_insert needs Hyprland 0.57 or newer") end
  _G._hv_field_report = on_report
  hl.on("hyprland.start", start_helper)
  -- Hyprland keeps this Lua state when the new config has a syntax error, so the helper has to come back here as well.
  hl.on("config.reloaded", start_helper)
  hl.on("config.unload", stop_helper)
end

return Field
