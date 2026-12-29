-- keys/submaps/char-capture.lua
-- Submaps that take one typed character for a command, as after `r` or `f` (US layout).

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local common = require("hyprvim.keys.submaps.common")

local CharCapture = {}

local SHIFTED_DIGITS = { ")", "!", "@", "#", "$", "%", "^", "&", "*", "(" } -- index = digit + 1

-- keycode = { plain, shifted }
local PUNCT = {
  MINUS = { "-", "_" },
  EQUAL = { "=", "+" },
  BRACKETLEFT = { "[", "{" },
  BRACKETRIGHT = { "]", "}" },
  BACKSLASH = { "\\", "|" },
  SEMICOLON = { ";", ":" },
  APOSTROPHE = { "'", '"' },
  COMMA = { ",", "<" },
  PERIOD = { ".", ">" },
  SLASH = { "/", "?" },
  GRAVE = { "`", "~" },
}

---@param on_char fun(char: string, mods: string, key: string)
---@return table[]
local function char_rows(on_char)
  local rows = {}
  local function add(mods, key, char)
    local chord = mods == "" and key or (mods .. " + " .. key)
    table.insert(rows, { chord, function() on_char(char, mods, key) end })
  end

  add("", "SPACE", " ")
  add("", "TAB", "\t")
  for char in ("abcdefghijklmnopqrstuvwxyz"):gmatch(".") do
    add("", char:upper(), char)
    add("SHIFT", char:upper(), char:upper())
  end
  for digit = 0, 9 do
    add("", tostring(digit), tostring(digit))
    add("SHIFT", tostring(digit), SHIFTED_DIGITS[digit + 1])
  end
  for key, chars in pairs(PUNCT) do
    add("", key, chars[1])
    add("SHIFT", key, chars[2])
  end
  return rows
end

---@param spec { name: string, on_char: fun(char: string, mods: string, key: string), on_cancel: fun(), exit_vim?: fun(), on_exit?: fun(ctx: SubmapContext) }  on_char: gets the typed character and the chord that typed it
function CharCapture.define(spec)
  Submap.define({
    name = spec.name,
    operator = true,
    escape = spec.on_cancel,
    on_exit = spec.on_exit,
    catchall = "stay",
    binds = function()
      local rows = common.exit_rows()
      for _, row in ipairs(rows) do
        row[2] = spec.exit_vim or row[2]
      end
      for _, row in ipairs(char_rows(spec.on_char)) do
        table.insert(rows, row)
      end
      return rows
    end,
  }).setup()
end

return CharCapture
