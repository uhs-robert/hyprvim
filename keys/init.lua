-- keys/init.lua
-- Global activation binds and all submap definitions.
-- Called from hyprvim/init.lua after vim.setup() and whichkey.start().

local Config = require("hyprvim.config") ---@class HyprVimConfigModule
local App = require("hyprvim.hypr.app") ---@class HyprVimApp
local common = require("hyprvim.keys.submaps.common")
local leader = (Config.keys or {}).leader or "SUPER"
local act = (Config.keys or {}).activate or "V"

--- Wrap a global bind so that an app set to `off` gets the key instead.
--- @param action fun()
--- @return fun(): table|nil
local function unless_off(action)
  return function()
    if App.is_off() then return { pass_event = true } end
    action()
  end
end

local enter_vim = unless_off(function()
  local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
  require("hyprvim.vim").count.clear()
  Submap.started_by_focus = false
  Submap.enter("NORMAL")
end)

-- Global Activation: Enters NORMAL mode, or NAVIGATE in an app set to it.
-- The key list picks the binds outside every submap by the "HyprVim: " that starts their descriptions.
hl.bind(leader .. " + " .. act, function()
  -- Pressed in a launcher or popup, where the exit bind of the mode behind it is not live. Marks and registers can wait
  -- over an `off` app too.
  if require("hyprvim.lib.submap").is_waiting() then return require("hyprvim.vim").exit() end
  return enter_vim()
end, { desc = "HyprVim: Enter NORMAL mode, or NAVIGATE in a file explorer" })

local navigate_chord = common.navigate_chord()
if navigate_chord then
  hl.bind(navigate_chord, unless_off(common.navigate_by_hand), { desc = "HyprVim: Enter NAVIGATE mode" })
end

-- Global WhichKey Toggles
if Config.which_key and Config.which_key.enabled then
  local wk = require("hyprvim.whichkey") ---@class WhichKey
  hl.bind(leader .. " + SHIFT + SLASH", unless_off(function() wk.toggle() end), { desc = "HyprVim: Toggle WhichKey" })
  -- Escape and BackSpace close an open HUD and stop there; with the HUD hidden they reach the focused app as usual.
  local function close_or_pass()
    if not wk.is_visible() then return { pass_event = true } end
    wk.close()
  end
  hl.bind("ESCAPE", close_or_pass)
  hl.bind("BackSpace", close_or_pass)
end

-- Load all submap definitions.
require("hyprvim.keys.submaps").setup()
