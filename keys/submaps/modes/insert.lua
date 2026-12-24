-- keys/submaps/modes/insert.lua

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local common = require("hyprvim.keys.submaps.common")

Submap.define({
  name = "INSERT",
  kind = "insert",
  escape = function() Submap.enter(Submap.kind(Submap.previous) == "navigate" and "NAVIGATE" or "NORMAL") end,
  back = false,
  binds = common.exit_rows(),
}).setup()
