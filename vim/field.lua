-- vim/field.lua
-- Swaps NAVIGATE for INSERT while a text field has the focus, from the reports of a helper program
-- (scripts/hyprvim-field-watch). A report can be late, wrong or missing, so whatever is unsure ends in INSERT: the keys of
-- NAVIGATE would edit the field or trash a file.

local Config = require("hyprvim.config") ---@class HyprVimConfigModule
local Utils = require("hyprvim.lib.utils") ---@class HyprVimUtils
local Bind = require("hyprvim.lib.bind") ---@class HyprVimBindLib
local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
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

---Run of the latest accepted report. It grows when a helper ends before HyprVim stops it.
local last_run = 0

---Whether `has_focus` comes from a report. After the end of a helper it is only a guess until the next one reports.
local is_focus_known = false

---No helper watches, so a field can have the focus unseen.
local function forget_focus()
  Field.has_focus, is_focus_known = false, false
end

---Whether another window got the focus behind a layer, and the field in it still has to be looked at.
local is_window_unchecked = false

---Swap an active NAVIGATE, or one of its selecting modes, for INSERT.
local function enter_insert()
  if Submap.is_held() or Submap.kind(Submap.active()) ~= "navigate" then return end
  local win = hl.get_active_window()
  -- A NAVIGATE entered by hand in HyprVim's own terminals has nothing to type in.
  if win and win.class:find("^hyprvim%-") then return end
  Submap.enter("INSERT", { for_field = "focused" })
end

---Whether a field can act on the active INSERT. In a text app NORMAL would follow it, whose keys would edit the text that
---may be typed by then, so there it waits for the way back.
---@param claim "awaited"|"focused"
---@return boolean
local function is_insert_for_field(claim) return Submap.insert_for_field == claim and Submap.returns_to_navigate() end

local function on_gained()
  if is_insert_for_field("awaited") and not Submap.is_held() then Submap.insert_for_field = "focused" end
  enter_insert()
end

local function on_lost()
  if not is_insert_for_field("focused") or Submap.is_held() or Submap.active() ~= "INSERT" then return end
  Submap.enter("NAVIGATE")
end

---Take up an INSERT that a field started again after a visit to a text app, where the reports did not count.
local function resume_insert()
  if not Submap.returns_to_navigate() then
    Submap.is_away_from_field = true
    return
  end
  if not Submap.is_away_from_field or Submap.is_held() or Submap.active() ~= "INSERT" then return end
  Submap.is_away_from_field = false
  if Field.has_focus then
    Submap.insert_for_field = "focused"
  elseif Submap.insert_for_field == "focused" and is_focus_known then
    Submap.enter("NAVIGATE")
  end
end

---Treat a field in the window that just got the focus as gained. A move from one field to the next sends no report. If
---the field was in the window before, its loss follows and brings NAVIGATE back.
function Field.check_new_window()
  is_window_unchecked = Submap.is_held()
  if Submap.insert_for_field then return resume_insert() end
  if Field.has_focus then enter_insert() end
end

---Look at the window that got the focus behind the layer that just closed.
function Field.check_after_layer()
  if is_window_unchecked then Field.check_new_window() end
end

---Whether Escape belongs to the app, which closes a dialog or a completion with it. The loss of the field then ends INSERT.
---@return boolean
function Field.takes_escape() return Field.has_focus and is_insert_for_field("focused") end

---Called by the helper through `hyprctl eval`. Drops what an earlier helper still had on its way when it ended. Reports of
---one helper cannot overtake each other: it waits for each call, and Hyprland drops a call that timed out.
---@param from string  token of the helper that reports
---@param run integer
---@param has_focus boolean
local function on_report(from, run, has_focus)
  if from ~= token or run < last_run then return end
  -- A run starts with a gain, so this means that the helper ended. The field may still have the focus, and its INSERT stays.
  local has_helper_ended = run > last_run and not has_focus
  last_run = run
  if has_helper_ended then return forget_focus() end
  -- The end can be reported twice, by the helper and by the script that supervises it.
  if has_focus == Field.has_focus then return end
  Field.has_focus, is_focus_known = has_focus, true
  local react = has_focus and on_gained or on_lost
  react()
end

---@param problem string
local function warn(problem)
  if not (Config.notifications.all or Config.notifications.warnings) then return end
  hl.notification.create({ text = "HyprVim: " .. problem, icon = "warning", timeout = 15000 })
end

---Stop the helper. It watches the owner file and ends when that no longer names it.
local function stop_helper()
  token = nil
  forget_focus()
  os.remove(owner_file)
end

---Start a helper in place of any earlier one.
local function start_helper()
  forget_focus()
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
