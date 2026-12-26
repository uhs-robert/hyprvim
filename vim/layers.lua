-- vim/layers.lua
-- Step aside while a launcher or popup (a layer surface) has the keyboard.
--
-- Hyprland 0.57 has no field or event for the layer that has the keyboard. An exclusive layer counts
-- as having it while it is open. An on-demand one shares it with the window behind it, so whether that one has it is a
-- guess from the events around it.

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local Bind = require("hyprvim.lib.bind") ---@class HyprVimBindLib
local Focus = require("hyprvim.vim.focus") ---@class VimFocus
local Field = require("hyprvim.vim.field") ---@class VimField

--- @class VimLayers
local Layers = {}

local NONE, EXCLUSIVE, ON_DEMAND = 0, 1, 2 -- keyboard_interactivity
local TOP = 2 -- layer; 0 and 1 are below the windows
local FULLSCREEN = 2 -- fullscreen_mode; 1 is maximized

---Addresses of the layers taken to have the keyboard. An on-demand one stays in here until it closes, stops taking keys
---or a window gets the focus: with `mouse_refocus = false` it keeps the keyboard after the pointer leaves it.
---@type table<string, true>
local assumed = {}

---Addresses of the layers that took no keys when last looked at. One that is on demand at a later key press may have taken
---the keyboard as an exclusive layer in between, which sends no event. Quickshell popups do that when they open on hover
---and are then clicked. It counts once only, or a bar that stays open would hold the mode again after every focus change.
---@type table<string, true>
local took_no_keys = {}

---Where the pointer was when a window last got the focus. If it has not moved since, it did not give a layer the
---keyboard, even when it rests on one.
---@type HL.Vec2|nil
local pointer_at_focus = nil

---Whether the pointer moved onto a layer since a window last got the focus.
---@param layer HL.LayerSurface
---@return boolean
local function is_hovered(layer)
  local pointer = hl.get_cursor_pos()
  if not pointer then return false end
  if pointer_at_focus and pointer.x == pointer_at_focus.x and pointer.y == pointer_at_focus.y then return false end
  local is_inside = pointer.x >= layer.x
    and pointer.x < layer.x + layer.w
    and pointer.y >= layer.y
    and pointer.y < layer.y + layer.h
  if not is_inside or layer.layer < TOP then return false end
  if layer.layer > TOP or layer.above_fullscreen then return true end
  local workspace = layer.monitor and layer.monitor.active_workspace
  return not (workspace and workspace.has_fullscreen and workspace.fullscreen_mode == FULLSCREEN)
end

---Hand the keys to the layers or take them back, whichever fits now.
---@param opts? { closing?: string, is_key_press?: boolean, is_focus_change?: boolean }  closing: address of a layer that is still listed while it closes
local function hand_over_keys(opts)
  opts = opts or {}
  local has_keys = false
  for _, layer in ipairs(hl.get_layers()) do
    local address, interactivity = layer.address, layer.keyboard_interactivity
    if layer.mapped and address ~= opts.closing then
      if interactivity == EXCLUSIVE then
        assumed[address] = true
      elseif interactivity == NONE then
        assumed[address] = nil
        took_no_keys[address] = true
      elseif interactivity == ON_DEMAND and (opts.is_key_press or opts.is_focus_change) then
        if opts.is_key_press and (took_no_keys[address] or is_hovered(layer)) then assumed[address] = true end
        took_no_keys[address] = nil
      end
      has_keys = has_keys or assumed[address] ~= nil
    end
  end
  if has_keys then return Submap.hold() end
  if not Submap.is_held() then return end
  Submap.release()
  Field.check_after_layer()
  -- The last window can have closed behind the layer, and then no focus event follows.
  Focus.check_for_no_window()
end

---@param layer HL.LayerSurface
local function on_opened(layer)
  if layer.keyboard_interactivity ~= NONE then assumed[layer.address] = true end
  hand_over_keys()
end

---@param layer HL.LayerSurface
local function on_closed(layer)
  assumed[layer.address], took_no_keys[layer.address] = nil, nil
  hand_over_keys({ closing = layer.address })
end

local function on_window_active()
  assumed = {}
  pointer_at_focus = hl.get_cursor_pos()
  hand_over_keys({ is_focus_change = true })
end

---Runs before the binds of the same key, so the first key typed already reaches a layer that took the keyboard after it
---was opened, which sends no event.
---@param _keycode integer
---@param _time_ms integer
---@param state integer  0 = key-up
local function on_key(_keycode, _time_ms, state)
  if state == 0 then return end
  if not Submap.is_held() and not Submap.registry[hl.get_current_submap()] then return end
  hand_over_keys({ is_key_press = true })
end

---A reload turns HyprVim off, see `Focus.start`. The new Lua state can't see a waiting mode, so that one ends here.
local function on_unload()
  if Submap.is_waiting() then Focus.leave_vim() end
end

---Register after the focus handler, so that a held mode is fitted to the new window before it goes live.
function Layers.start()
  -- Older versions lack some of these events and fields, and an unknown event is a config error.
  if not Bind.is_hyprland_57 then return end
  hl.on("layer.opened", on_opened)
  hl.on("layer.closed", on_closed)
  hl.on("window.active", on_window_active)
  hl.on("input.keyboard.key", on_key)
  hl.on("config.unload", on_unload)
  hl.on("config.reloaded", function() hand_over_keys() end)
end

return Layers
