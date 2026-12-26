-- keys/submaps/modes/insert.lua

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local vim = require("hyprvim.vim") ---@class Vim
local wk = require("hyprvim.whichkey") ---@class WhichKey
local common = require("hyprvim.keys.submaps.common")

local function escape()
  if vim.field.takes_escape() then
    wk.close()
    return { pass_event = true }
  end
  Submap.enter(Submap.kind(Submap.previous) == "navigate" and "NAVIGATE" or "NORMAL")
end

Submap.define({
  name = "INSERT",
  kind = "insert",
  escape = escape,
  back = false,
  binds = common.exit_rows(),
}).setup()
