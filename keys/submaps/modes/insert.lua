-- keys/submaps/modes/insert.lua

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local App = require("hyprvim.hypr.app") ---@class HyprVimApp
local common = require("hyprvim.keys.submaps.common")

local function escape()
  local is_navigate_session = Submap.field_claim or Submap.kind(Submap.previous) == "navigate" or App.is_navigate()
  if not is_navigate_session then return Submap.enter("NORMAL") end
  if Submap.is_in_field() and Submap.returns_to_navigate() then
    return Submap.enter("NORMAL", { for_field = "focused" })
  end
  Submap.enter("NAVIGATE")
end

Submap.define({
  name = "INSERT",
  kind = "insert",
  escape = escape,
  back = false,
  binds = common.exit_rows(),
}).setup()
