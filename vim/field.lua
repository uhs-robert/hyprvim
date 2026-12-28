-- vim/field.lua
-- Swaps NAVIGATE for INSERT while a text field has the focus, and ends NORMAL with the field, from the reports of a helper
-- program (scripts/hyprvim-field-watch). A report can be late, wrong or missing, so whatever is unsure ends in INSERT: the
-- keys of NAVIGATE would edit the field or trash a file, and those of NORMAL would act on every file.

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

---Whether another window got the focus behind a layer, and the field in it still has to be looked at.
local is_window_unchecked = false

---NORMAL that has to come back with its field, because the field lost the focus to a layer or prompt.
---@type { window: string|nil }|nil
local waiting_normal = nil

---How long after the layer or prompt the field may take to report itself. A later one is a new visit and starts in INSERT.
local RETURN_MS = 500

---@param class string
---@return boolean
local function is_own_window(class) return class:find("^hyprvim%-") ~= nil end

---Take a field that has the focus to be in the focused window. A move from one field to the next sends no report. If the
---field was in the window before, its loss follows.
function Field.follow_window()
  local win = hl.get_active_window()
  -- HyprVim's own prompt is a visit that ends where it began.
  if not win or is_own_window(win.class) then return end
  Submap.field_window = Field.has_focus and win.address or nil
  if waiting_normal and waiting_normal.window ~= win.address then waiting_normal = nil end
end

---End a mode that worked on a field, together with a half-typed command.
---@param mode string
---@param opts? { for_field?: "focused" }
local function leave_text(mode, opts)
  require("hyprvim.vim.focus").drop_command()
  Submap.enter(mode, opts)
end

---No helper watches, so a field can have the focus unseen, and nothing would end NORMAL when it goes.
local function forget_focus()
  Field.has_focus, Submap.is_field_known, Submap.field_window = false, false, nil
  if Submap.field_claim == "focused" and Submap.kind(Submap.active()) == "text" then
    leave_text("INSERT", { for_field = "focused" })
  end
end

---Swap an active NAVIGATE, or one of its selecting modes, for INSERT, or for the NORMAL that waits for this field.
local function enter_field()
  if Submap.is_held() or Submap.kind(Submap.active()) ~= "navigate" then return end
  local win = hl.get_active_window()
  -- A NAVIGATE entered by hand in HyprVim's own terminals has nothing to type in.
  if win and is_own_window(win.class) then return end
  local mode = waiting_normal and "NORMAL" or "INSERT"
  waiting_normal = nil
  Submap.enter(mode, { for_field = "focused" })
end

---Whether a field can act on the active mode. In a text app NORMAL would follow INSERT, and its keys would edit the text
---that may be typed by then, so there INSERT waits for the way back.
---@param claim "awaited"|"focused"
---@return boolean
local function is_claimed(claim) return Submap.field_claim == claim and Submap.returns_to_navigate() end

local function on_gained()
  Field.follow_window()
  if is_claimed("awaited") and not Submap.is_held() then Submap.field_claim = "focused" end
  enter_field()
end

local function on_lost()
  local window = Submap.field_window
  if Submap.is_held() or Submap.is_suspended() then
    if Submap.field_claim == "focused" and Submap.kind(Submap.current) == "text" then
      waiting_normal = { window = window }
      -- An edit that is under way will be skipped, and nothing else would end its operator mode.
      if Submap.is_held() then leave_text("NORMAL") end
    end
    Submap.field_window = nil
    return
  end
  Submap.field_window = nil
  if not is_claimed("focused") then return end
  local kind = Submap.kind(Submap.active())
  if kind == "insert" or kind == "text" then leave_text("NAVIGATE") end
end

---Handler for `keybinds.submap`: once a mode is back after a layer or prompt, stop waiting for the field. When the field
---was back first, stop at once, or a new visit within `RETURN_MS` would start in NORMAL.
---@param name string|nil
local function on_submap(name)
  local waited_for = waiting_normal
  if not waited_for or not Submap.registry[name] then return end
  if Submap.kind(name) == "text" and Submap.is_in_field() then
    waiting_normal = nil
    return
  end
  hl.timer(function()
    if waiting_normal == waited_for then waiting_normal = nil end
  end, { timeout = RETURN_MS, type = "oneshot" })
end

---End a pending operator or selection on a click in a file explorer's field. The click can move the focus to the files, and
---the next key would act on those before the loss of the field is reported.
local function end_command_on_click()
  local active = Submap.active()
  if active == "NORMAL" or Submap.kind(active) ~= "text" or not Submap.is_in_explorer_field() then return end
  leave_text("NORMAL")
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
    Submap.field_claim = "focused"
  elseif Submap.field_claim == "focused" and Submap.is_field_known then
    Submap.enter("NAVIGATE")
  end
end

---Treat a field in the window that just got the focus as gained, see `Field.follow_window`.
function Field.check_new_window()
  is_window_unchecked = Submap.is_held()
  Field.follow_window()
  if Submap.field_claim then return resume_insert() end
  if Field.has_focus then enter_field() end
end

---Look at the window that got the focus behind the layer that just closed.
function Field.check_after_layer()
  if is_window_unchecked then Field.check_new_window() end
end

---Called by the helper through `hyprctl eval`. Drops what an earlier helper still had on its way when it ended. Reports of
---one helper cannot overtake each other: it waits for each call, and Hyprland drops a call that timed out.
---@param from string  token of the helper that reports
---@param run integer
---@param has_focus boolean
local function on_report(from, run, has_focus)
  if from ~= token or run < last_run then return end
  -- A run starts with a gain, so this means that the helper ended. The field may still have the focus.
  local has_helper_ended = run > last_run and not has_focus
  last_run = run
  if has_helper_ended then return forget_focus() end
  -- The end can be reported twice, by the helper and by the script that supervises it.
  if has_focus == Field.has_focus then return end
  Field.has_focus, Submap.is_field_known = has_focus, true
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
  Bind.key(Bind.MOUSE_BUTTONS, end_command_on_click, nil, {
    ignore_mods = true,
    non_consuming = true,
    transparent = true,
    submap_universal = true,
  })
  hl.on("keybinds.submap", on_submap)
  hl.on("hyprland.start", start_helper)
  -- Hyprland keeps this Lua state when the new config has a syntax error, so the helper has to come back here as well.
  hl.on("config.reloaded", start_helper)
  hl.on("config.unload", stop_helper)
end

return Field
