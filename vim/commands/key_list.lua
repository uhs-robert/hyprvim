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
---@field from? string  submap whose `group` row opens this one; with no such row it gets a section of its own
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
  { "SURROUND",        title = "NORMAL: surround",  from = "YANK",     group = "+Surround" },
  { "SURROUND-INSIDE",                              from = "SURROUND", group = "+Inner",  label = "Inner" },
  { "SURROUND-AROUND",                              from = "SURROUND", group = "+Around", label = "Around" },
  { "SET-MARK",        title = "Marks",             from = "NORMAL",   group = "+Set-Mark" },
  { "MARKS",                                        from = "NORMAL",   group = "+Marks" },
  { "DELETE-MARK",                                  from = "DELETE",   group = "+Delete Mark" },
  { "REGISTERS",       title = "Registers",         from = "NORMAL",   group = "+Registers" },
  -- These three take a typed character, so only a keymap of the user's own has anything to list.
  { "R-CHAR",          title = "Replace character", from = "NORMAL",   group = "+Replace Char" },
  { "F-CHAR",          title = "Find on the line" },
  { "SURROUND-CHAR",   title = "Surround: delimiter" },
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
---@param saved_binds string  file from `HyprCtl.save_binds`
---@return { key: string, desc: string }[]
local function read_binds(submap, saved_binds)
  local items = HyprCtl.build_items(submap, saved_binds)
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
  -- A chord such as CTRL+G takes a space after it; the `+` key itself does not.
  if #key == 1 and not prefix:find("%u%u%u%+") then return prefix .. key end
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
---@return { [1]: string, [2]: string }[]
local function table_rows(source, binds, prefix)
  local order, keys_of, names = {}, {}, {}
  for _, bind in ipairs(binds) do
    if NAME_ROWS[source[1]] and bind.key == bind.desc and bind.key:match("^[A-Za-z0-9]$") then
      names[bind.key] = true
    else
      -- The `+` that marks a menu goes; a description that is only `+` is the user's own.
      local desc = bind.desc:gsub("^%+(.)", "%1")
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

---What is typed to open a source's menu, by the first key that does.
---@param source KeyListSource
---@param binds table<string, { key: string, desc: string }[]>
---@param prefixes table<string, string>
---@return string|nil  nil when the user's keymaps leave no key under the menu's name
local function menu_prefix(source, binds, prefixes)
  if not source.from then return "" end
  for _, bind in ipairs(binds[source.from]) do
    if bind.desc == source.group then return typed(prefixes[source.from], readable(bind.key)) end
  end
end

---@param saved_binds string  file from `HyprCtl.save_binds`
---@return string markdown
local function render(saved_binds)
  local binds, prefixes, section_of, shown = {}, {}, {}, {}
  local function add_section(title)
    shown[#shown + 1] = { title = title, rows = {} }
    return shown[#shown]
  end

  local current
  for _, source in ipairs(SOURCES) do
    local submap = source[1]
    binds[submap] = read_binds(submap, saved_binds)
    local prefix = menu_prefix(source, binds, prefixes)
    if source.title then current = add_section(source.title) end

    local section = current
    local parent = section_of[source.from]
    if not prefix then
      -- Its keys are then listed as typed inside the menu, and so are those of the menus it opens.
      section = add_section(source.group:sub(2) .. " menu of " .. parent.title .. ", after the key that opens it")
      section.is_detached = true
    elseif parent and parent.is_detached then
      section = parent
    end
    section_of[submap] = section
    prefixes[submap] = prefix or ""

    for _, row in ipairs(table_rows(source, binds[submap], prefixes[submap])) do
      section.rows[#section.rows + 1] = row
    end
  end

  local out = {
    "# HyprVim Keys",
    "",
    "The keys bound right now, your `keymaps` with a `desc` included. Type a count before a key to repeat it, as in `5j`.",
    "`ESC` leaves a mode or a menu, and a key that is not in a menu leaves it too. In NORMAL and NAVIGATE `ESC` goes to",
    "the app.",
    "Some keys that repeat a row are not listed. The key that exits HyprVim in NORMAL does so in every mode, and `SPACE`",
    "or `?` toggles WhichKey in other modes and menus too. After `d`, `c`, `y`, `i` or `a`, a capital `W`, `E`, `B`, `P`,",
    "`I` or `A` does what the small letter does, except that `cW` does what `ce` does and `cE` is not bound.",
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

local out_path = assert(arg[1], "usage: key_list.lua OUT")
local file = assert(io.open(out_path, "w"))
local saved_binds = out_path .. ".binds"
HyprCtl.save_binds(saved_binds)
file:write(render(saved_binds))
file:close()
os.remove(saved_binds)
