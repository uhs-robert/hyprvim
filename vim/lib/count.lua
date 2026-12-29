-- vim/lib/count.lua
-- VimCount accumulator for vim motions (5j, 3dw, etc.)

local Config = require("hyprvim.config") ---@class HyprVimConfigModule
local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland

--- @class VimCount
local VimCount = {}

---@type integer  current accumulated running count value (0 = no count entered yet)
local RUNNING_COUNT = 0
---@type integer  digits typed after an operator (the 3 of `2d3w`); kept apart so that the 0 of `2d0` stays a motion
local OPERATOR_COUNT = 0
local MAX_COUNT = Config.max_count or 1000

---Clamp to `config.max_count`; warns if clamped.
---@param value integer
---@return integer
local function clamp(value)
  if value <= MAX_COUNT then return value end
  local notifications = Config.notifications or {}
  if notifications.all or notifications.warnings then
    Hypr.notify(string.format("VimCount clamped to %d", MAX_COUNT), "hint", 2000)
  end
  return MAX_COUNT
end

---@param total integer
---@param digit integer|string
---@return integer
local function with_digit(total, digit)
  local n = tonumber(digit)
  if not n or n < 0 or n > 9 then return total end
  return clamp(total * 10 + n)
end

---Append a digit to the count accumulator.
---@param digit integer|string
function VimCount.append(digit) RUNNING_COUNT = with_digit(RUNNING_COUNT, digit) end

---Append a digit typed after an operator.
---@param digit integer|string
function VimCount.append_operator(digit) OPERATOR_COUNT = with_digit(OPERATOR_COUNT, digit) end

---Whether a digit was typed after the operator, so that a following 0 belongs to it.
---@return boolean
function VimCount.has_operator_count() return OPERATOR_COUNT > 0 end

---Return the current count (minimum 1) and reset the accumulator. The counts before and after an operator multiply.
---@return integer
function VimCount.get()
  local n = clamp(math.max(RUNNING_COUNT, 1) * math.max(OPERATOR_COUNT, 1))
  VimCount.clear()
  return n
end

---Return the accumulated count as a string without clearing it, or `""` if none.
---@return string
function VimCount.peek() return RUNNING_COUNT > 0 and tostring(RUNNING_COUNT) or "" end

---Reset the count accumulator without reading it.
function VimCount.clear()
  RUNNING_COUNT, OPERATOR_COUNT = 0, 0
end

---Handle the `0` key: go to line start when no count is building, otherwise append 0.
function VimCount.handle_zero()
  if RUNNING_COUNT == 0 then
    hl.dispatch(hl.dsp.send_shortcut({ mods = "", key = "HOME", window = "activewindow" }))
  else
    VimCount.append(0)
  end
end

---Visual-mode variant of `handle_zero`: Shift+Home selects to line start instead.
function VimCount.handle_zero_visual()
  if RUNNING_COUNT == 0 then
    hl.dispatch(hl.dsp.send_shortcut({ mods = "SHIFT", key = "HOME", window = "activewindow" }))
  else
    VimCount.append(0)
  end
end

---Wrap `fn` to clear the count accumulator before calling it.
---@param fn fun()
---@return fun()
function VimCount.clear_then_fn(fn)
  return function()
    VimCount.clear()
    fn()
  end
end

return VimCount
