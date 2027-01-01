#!/usr/bin/env lua
-- vim/commands/key_list.lua
-- `lua key_list.lua OUT`: write the bound keys of HyprVim to OUT as markdown, for `gh` and `:help keys`.

local dir = debug.getinfo(1, "S").source:sub(2):match("(.*/)") or "./"
dofile(dir .. "../../loader.lua")

local HyprCtl = require("hyprvim.whichkey.lib.hyprctl") ---@class HyprCtl
local Utils = require("hyprvim.lib.utils") ---@class HyprVimUtils

-- Marks the binds outside every submap as HyprVim's, among all those of the user.
local GLOBAL_TAG = "HyprVim: "

---@class KeyListSource
---@field [1] string  submap
---@field title? string  starts a section; without one the rows join the section above
---@field from? string  submap whose `group` row opens this one; the source is left out when there is no such row
---@field group? string
---@field label? string  put before each description

---@type KeyListSource[]
local SOURCES = {
  -- stylua: ignore start
  { "GLOBAL",          title = "From any app" },
  { "NORMAL",          title = "NORMAL mode" },
  { "GOTO",            title = "NORMAL: go",        from = "NORMAL",   group = "+Goto" },
  { "DELETE",          title = "NORMAL: delete",    from = "NORMAL",   group = "+Delete" },
  { "DELETE-INSIDE",                                from = "DELETE",   group = "+Inner",  label = "Inner" },
  { "DELETE-AROUND",                                from = "DELETE",   group = "+Around", label = "Around" },
  { "DELETE-GOTO",                                  from = "DELETE",   group = "+Go" },
  { "CHANGE",          title = "NORMAL: change",    from = "NORMAL",   group = "+Change" },
  { "CHANGE-INSIDE",                                from = "CHANGE",   group = "+Inner",  label = "Inner" },
  { "CHANGE-AROUND",                                from = "CHANGE",   group = "+Around", label = "Around" },
  { "CHANGE-GOTO",                                  from = "CHANGE",   group = "+Go" },
  { "YANK",            title = "NORMAL: yank",      from = "NORMAL",   group = "+Yank" },
  { "YANK-INSIDE",                                  from = "YANK",     group = "+Inner",  label = "Inner" },
  { "YANK-AROUND",                                  from = "YANK",     group = "+Around", label = "Around" },
  { "YANK-GOTO",                                    from = "YANK",     group = "+Go" },
  { "SET-MARK",        title = "Marks",             from = "NORMAL",   group = "+Set-Mark" },
  { "MARKS",                                        from = "NORMAL",   group = "+Marks" },
  { "DELETE-MARK",                                  from = "DELETE",   group = "+Delete Mark" },
  { "REGISTERS",       title = "Registers",         from = "NORMAL",   group = "+Registers" },
  -- These two take a typed character, so only a keymap of the user's own has anything to list.
  { "R-CHAR",          title = "Replace character", from = "NORMAL",   group = "+Replace Char" },
  { "F-CHAR",          title = "Find on the line" },
  { "INSERT",          title = "INSERT mode" },
  { "VISUAL",          title = "VISUAL mode" },
  { "G-VISUAL",                                     from = "VISUAL",   group = "+Goto" },
  { "V-INSIDE",                                     from = "VISUAL",   group = "+Inner",  label = "Inner" },
  { "V-AROUND",                                     from = "VISUAL",   group = "+Around", label = "Around" },
  { "V-LINE",          title = "Line-wise VISUAL mode" },
  { "G-VLINE",                                      from = "V-LINE",   group = "+Go Line" },
  { "NAVIGATE",        title = "NAVIGATE mode" },
  { "NAV-GOTO",                                     from = "NAVIGATE", group = "+Goto" },
  { "NAV-VISUAL",      title = "NAVIGATE: extending a selection" },
  { "NAV-VISUAL-GOTO",                              from = "NAV-VISUAL", group = "+Goto" },
  { "NAV-SELECT",      title = "NAVIGATE: selecting one by one" },
  { "NAV-SELECT-GOTO",                              from = "NAV-SELECT", group = "+Goto" },
  -- stylua: ignore end
}

-- The row that opens these stays in its parent's table: a mode's keys are not typed after it, and `r` is a command of
-- its own, whatever the user binds in R-CHAR.
local KEEPS_GROUP_ROW = { ["R-CHAR"] = true, ["NAV-VISUAL"] = true, ["NAV-SELECT"] = true }

local MODIFIERS = { C = "CTRL", A = "ALT", M = "SUPER", S = "SHIFT" }
local KEY_NAMES = { RET = "RETURN", BS = "BACKSPACE" }

---Spell a which-key name the way the guide does: "M-n" -> "SUPER+N".
---@param key string
---@return string
local function readable(key)
  local mods = {}
  while key:match("^[CAMS]%-.") do
    mods[#mods + 1] = MODIFIERS[key:sub(1, 1)]
    key = key:sub(3)
  end
  key = KEY_NAMES[key] or key
  if #mods == 0 then return key end
  if #key == 1 then key = key:upper() end
  mods[#mods + 1] = key
  return table.concat(mods, "+")
end

local is_read_failed = false

---Bound keys of a submap that have a description, named and ordered as in the which-key HUD.
---@param submap string
---@return { key: string, desc: string }[]
local function read_binds(submap)
  local items = HyprCtl.build_items(submap)
  if not items then
    is_read_failed = true
    return {}
  end
  local tsv = Utils.pread("printf %s " .. Utils.sh_escape(items) .. " | jq -r '.[] | [.key, .desc] | @tsv'")
  local binds = {}
  for line in tsv:gmatch("[^\n]+") do
    local key, desc = line:match("^([^\t]*)\t(.*)$")
    if key then
      local unescaped = key:gsub("\\\\", "\\")
      binds[#binds + 1] = { key = unescaped, desc = (desc:gsub("\\\\", "\\")) }
    end
  end
  if submap ~= "GLOBAL" then return binds end

  local own = {}
  for _, bind in ipairs(binds) do
    if bind.desc:sub(1, #GLOBAL_TAG) == GLOBAL_TAG then
      own[#own + 1] = { key = bind.key, desc = bind.desc:sub(#GLOBAL_TAG + 1) }
    end
  end
  return own
end

---@param prefix string
---@param key string
---@return string
local function typed(prefix, key)
  if prefix == "" then return key end
  if #key == 1 and not prefix:find("+", 1, true) then return prefix .. key end
  return prefix .. " " .. key
end

---Shorten mark and register names: a, b, ... z, A, ... -> "a-z,A-Z".
---@param names table<string, true>
---@return string
local function ranges(names)
  local out = {}
  for _, class in ipairs({ "abcdefghijklmnopqrstuvwxyz", "ABCDEFGHIJKLMNOPQRSTUVWXYZ", "0123456789" }) do
    local first, last
    local function close()
      if first then out[#out + 1] = first == last and first or (first .. "-" .. last) end
      first = nil
    end
    for char in class:gmatch(".") do
      if names[char] then
        first, last = first or char, char
      else
        close()
      end
    end
    close()
  end
  return table.concat(out, ",")
end

---@param text string
---@return string  `text` as a markdown code span that can stand in a table cell
local function code(text)
  text = text:gsub("|", "\\|")
  if text:find("`", 1, true) then return "`` " .. text .. " ``" end
  return "`" .. text .. "`"
end

local NAME_ROWS = {
  ["SET-MARK"] = "Set the mark of that name",
  MARKS = "Jump to the mark of that name, if set",
  ["DELETE-MARK"] = "Delete the mark of that name",
  REGISTERS = "Use the register of that name",
}

---Table rows of one submap, with the keys that do the same thing on one row.
---@param source KeyListSource
---@param binds { key: string, desc: string }[]
---@param prefix string
---@param opened table<string, true>  group rows that have their own rows further down
---@return { [1]: string, [2]: string }[]
local function table_rows(source, binds, prefix, opened)
  local order, keys_of, names = {}, {}, {}
  for _, bind in ipairs(binds) do
    if NAME_ROWS[source[1]] and bind.key == bind.desc then
      names[bind.key] = true
    elseif not opened[bind.desc] then
      local desc = bind.desc:gsub("^%+", "")
      if source.label then desc = source.label .. " " .. desc:lower() end
      if not keys_of[desc] then
        keys_of[desc] = {}
        order[#order + 1] = desc
      end
      table.insert(keys_of[desc], code(typed(prefix, readable(bind.key))))
    end
  end

  local rows = {}
  if next(names) then rows[1] = { code(prefix .. "{" .. ranges(names) .. "}"), NAME_ROWS[source[1]] } end
  for _, desc in ipairs(order) do
    rows[#rows + 1] = { table.concat(keys_of[desc], " "), (desc:gsub("|", "\\|")) }
  end
  return rows
end

---@return string markdown
local function render()
  local binds, prefixes, opened, shown = {}, {}, {}, {}

  -- Found first, so that a parent's table can leave out the group rows that are expanded.
  for _, source in ipairs(SOURCES) do
    local submap = source[1]
    binds[submap] = read_binds(submap)
    local prefix = ""
    if source.from then
      prefix = nil
      for _, bind in ipairs(prefixes[source.from] and binds[source.from] or {}) do
        if bind.desc == source.group then
          prefix = typed(prefixes[source.from], readable(bind.key))
          break
        end
      end
    end
    prefixes[submap] = prefix
    if prefix and source.from and not KEEPS_GROUP_ROW[submap] and #binds[submap] > 0 then
      opened[source.from] = opened[source.from] or {}
      opened[source.from][source.group] = true
    end
  end

  local section
  for _, source in ipairs(SOURCES) do
    if source.title then
      section = { title = source.title, rows = {} }
      shown[#shown + 1] = section
    end
    local submap = source[1]
    if prefixes[submap] then
      for _, row in ipairs(table_rows(source, binds[submap], prefixes[submap], opened[submap] or {})) do
        section.rows[#section.rows + 1] = row
      end
    end
  end

  local out = {
    "# HyprVim Keys",
    "",
    "The keys bound right now, your `keymaps` with a `desc` included. Type a count before a key to repeat it, as in `5j`.",
    "`ESC` leaves a mode or a menu. In NORMAL and NAVIGATE it goes to the app.",
    "`:help` lists the `:` commands. Close this list with `:q`.",
    "",
  }
  if is_read_failed then
    out[#out + 1] = "**Some keys could not be read. Check that `jq` is installed.**"
    out[#out + 1] = ""
  end
  for _, part in ipairs(shown) do
    if #part.rows > 0 then
      out[#out + 1] = "## " .. part.title
      out[#out + 1] = ""
      out[#out + 1] = Utils.markdown_table({ "Key", "Description" }, part.rows)
      out[#out + 1] = ""
    end
  end
  return table.concat(out, "\n")
end

local file = assert(io.open(assert(arg[1], "usage: key_list.lua OUT"), "w"))
file:write(render())
file:close()
