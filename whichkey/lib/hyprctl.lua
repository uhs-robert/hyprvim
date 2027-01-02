-- whichkey/lib/hyprctl.lua
-- Fetches whichkey HUD items from `hyprctl binds` via a jq filter.

local dir = debug.getinfo(1, "S").source:sub(2):match("(.*/)") or "./"

local Utils = require("hyprvim.lib.utils") ---@class HyprVimUtils
local pread = Utils.pread
local sh_escape = Utils.sh_escape

--- @class HyprCtl
local HyprCtl = {}

local JQ_FILE = dir .. "binds.jq"

--- Save the binds that have a description, for many calls of `build_items`. Hyprland takes a while to list them all.
--- @param path string
function HyprCtl.save_binds(path)
  local has_description = [['map(select((.description // "") != ""))']]
  os.execute("hyprctl binds -j 2>/dev/null | jq -c " .. has_description .. " > " .. sh_escape(path) .. " 2>/dev/null")
end

--- Build HUD items from `hyprctl binds` for any submap.
--- @param sm string
--- @param saved_binds? string  file from `save_binds` to read in place of the live binds
--- @return string|nil  JSON array string, or nil on error
function HyprCtl.build_items(sm, saved_binds)
  local read = saved_binds and ("cat " .. sh_escape(saved_binds)) or "hyprctl binds -j"
  local result =
    pread(read .. " 2>/dev/null | jq -c --arg sm " .. sh_escape(sm) .. " -f " .. sh_escape(JQ_FILE) .. " 2>/dev/null")
  if result == "" or result == "null" then return nil end
  return result
end

return HyprCtl
