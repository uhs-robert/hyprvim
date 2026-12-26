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

--- Spell a chord one way, whatever its case, spacing and modifier order.
--- @param chord string
--- @return string
local function normalized(chord)
  local names, seen = {}, {}
  for name in chord:upper():gmatch("[^%s+]+") do
    if not seen[name] then names[#names + 1] = name end
    seen[name] = true
  end
  table.sort(names)
  return table.concat(names, "+")
end

--- Chord that enters NAVIGATE in any app.
--- @return string|nil  nil when `keys.navigate` is false, or when the activate or exit chord already has that key
function Common.navigate_chord()
  local leader, activate, exit = Common.keys()
  local key = config.keys.navigate
  if not key then return nil end
  local chord = leader .. " + " .. key
  for _, taken in ipairs({ activate, exit }) do
    if normalized(chord) == normalized(leader .. " + " .. taken) then return nil end
  end
  return chord
end

--- Enter NAVIGATE whatever the focused app is set to, unless that is `off`.
function Common.navigate_by_hand()
  vim.count.clear()
  Submap.started_by_focus = false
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
