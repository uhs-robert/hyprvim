-- keys/submaps/vim-marks.lua
-- SET-MARK, MARKS (jump), DELETE-MARK

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local vim = require("hyprvim.vim") ---@class Vim
local marks = vim.marks
local common = require("hyprvim.keys.submaps.common")

local lowercase = "abcdefghijklmnopqrstuvwxyz"
local uppercase = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
local digits = "0123456789"

--- Build the rows besides the mark names.
local function static_rows(name)
  local rows = {}
  if name == "DELETE-MARK" then
    table.insert(rows, { "DELETE", function() marks.clear() end, "Clear all marks" })
    table.insert(rows, { "SHIFT + DELETE", function() marks.clear() end })
  else
    table.insert(rows, { "BackSpace", function() marks.dispatch_after() end })
  end
  if name == "MARKS" then
    table.insert(rows, { "APOSTROPHE", function() marks.jump_last() end, "Last window" })
    table.insert(rows, { "GRAVE", function() marks.jump_last() end, "Last window" })
    table.insert(rows, { "EQUAL", function() marks.enter_set() end, "Set mark" })
    table.insert(rows, { "MINUS", function() marks.enter_delete() end, "Delete mark" })
  end
  for _, row in ipairs(common.footer()) do
    table.insert(rows, row)
  end
  return rows
end

--- Build one row per mark name (a-z, A-Z, 0-9).
---
--- Whether a mark is set is checked when its key is pressed. The binds then never go stale, and the submap is defined
--- only once: Hyprland adds the binds of a repeated hl.define_submap to the old ones, so each key would run again.
--- @param action        fun(c: string)
--- @param only_existing boolean  true: the key of an unset mark cancels the command, and `action` says that it is not set
local function mark_rows(action, only_existing)
  local rows = {}

  local function add(key, c)
    table.insert(rows, {
      key,
      function()
        if only_existing and not marks.all()[c] then vim.registers.clear_pending() end
        action(c)
      end,
      -- The name itself, which the key list folds into one row.
      c,
    })
  end

  for c in lowercase:gmatch(".") do
    add(c, c)
  end
  for c in uppercase:gmatch(".") do
    add("SHIFT + " .. c:lower(), c)
  end
  for c in digits:gmatch(".") do
    add(c, c)
  end
  return rows
end

--- Register a mark submap.
--- @param name          string
--- @param action        fun(c: string)
--- @param only_existing boolean
local function mark_submap(name, action, only_existing)
  Submap.define({
    name = name,
    kind = "picker",
    escape = function() marks.dispatch_after() end,
    back = false,
    catchall = "cancel",
    binds = function()
      local rows = static_rows(name)
      for _, row in ipairs(mark_rows(action, only_existing)) do
        table.insert(rows, row)
      end
      return rows
    end,
  }).setup()
end

mark_submap("SET-MARK", function(c) marks.set(c) end, false)
mark_submap("MARKS", function(c) marks.jump(c) end, true)
mark_submap("DELETE-MARK", function(c) marks.delete(c) end, true)

marks.enter_set = function() Submap.enter("SET-MARK") end
marks.enter_jump = function() Submap.enter("MARKS") end
marks.enter_delete = function() Submap.enter("DELETE-MARK") end
