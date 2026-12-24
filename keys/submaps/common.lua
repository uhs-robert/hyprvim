-- keys/submaps/common.lua
-- Shared LEADER/ACT/EXIT keys and footer rows for submap specs

local wk = require("hyprvim.whichkey") ---@class WhichKey
local vim = require("hyprvim.vim") ---@class Vim
local config = require("hyprvim.config") ---@class HyprVimConfigModule
local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local Bind = require("hyprvim.lib.bind") ---@class HyprVimBindLib

local Common = {}

--- @return string leader, string activate, string exit
function Common.keys() return config.keys.leader or "SUPER", config.keys.activate or "V", config.keys.exit or "ESCAPE" end

--- Chord that enters NAVIGATE in any app.
--- @return string|nil  nil when `keys.navigate` is false
function Common.navigate_chord()
  local key = config.keys.navigate
  return key and (Common.keys() .. " + " .. key) or nil
end

--- Enter NAVIGATE whatever the focused app is set to, unless that is `off`.
function Common.navigate_by_hand()
  vim.count.clear()
  Submap.enter("NAVIGATE", { by_hand = true })
end

--- LEADER+ACT / LEADER+EXIT exit-vim rows.
--- @return table[]
function Common.exit_rows()
  local LEADER, ACT, EXIT = Common.keys()
  return {
    { LEADER .. " + " .. ACT, vim.exit, Bind.leave_submap_opts() },
    { LEADER .. " + " .. EXIT, vim.exit, Bind.leave_submap_opts() },
  }
end

--- Whichkey toggle + exit-vim footer rows.
--- @return table[]
function Common.footer()
  local rows = Common.exit_rows()
  table.insert(rows, 1, { "SPACE", wk.toggle })
  return rows
end

return Common
