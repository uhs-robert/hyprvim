--- Key binding helpers built on top of hl.bind.

local config = require("hyprvim.config")

--- @class HyprVimBindLib
local Bind = {
  leader = (config.keys or {}).leader or "SUPER",
}

--- Whether Hyprland is 0.57 or newer, whose rewritten keybind manager matches a key against the submap it was
--- pressed in, for the press and its key-up alike.
--- The which-key renderer loads this module in a plain `lua` process, where the `hl` global does not exist.
local KEYBINDS_V2 = (function()
  local version = type(hl) == "table" and type(hl.version) == "function" and hl.version() or nil
  if type(version) ~= "string" then return false end
  local major, minor = version:match("^(%d+)%.(%d+)")
  major, minor = tonumber(major), tonumber(minor)
  if not major then return false end
  return major > 0 or minor >= 57
end)()

Bind.is_hyprland_57 = KEYBINDS_V2

--- Every mouse button in Hyprland's bind names: left, right, middle, side, extra, forward, back, task.
Bind.MOUSE_BUTTONS =
  { "mouse:272", "mouse:273", "mouse:274", "mouse:275", "mouse:276", "mouse:277", "mouse:278", "mouse:279" }

--- @param value string|string[]
--- @return string[]
local function as_list(value)
  if type(value) == "table" then return value end
  return { value }
end

--- @param prefix string
--- @param key    string
--- @return string
local function with_prefix(prefix, key)
  if not prefix or prefix == "" then return key end
  return prefix .. " + " .. key
end

-- ── Chords ────────────────────────────────────────────────────────────────────

local SHIFTED_DIGITS = { ")", "!", "@", "#", "$", "%", "^", "&", "*", "(" } -- index = digit + 1

-- key name = { plain, shifted }
local PUNCTUATION = {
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

---@class TypedCharacter
---@field chord string
---@field mods  ""|"SHIFT"
---@field key   string
---@field char  string

--- Every character that a US keyboard types, with the chord that types it.
--- @return TypedCharacter[]
function Bind.typed_characters()
  local typed = {}
  local function add(mods, key, char)
    typed[#typed + 1] = { chord = with_prefix(mods, key), mods = mods, key = key, char = char }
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
  for key, chars in pairs(PUNCTUATION) do
    add("", key, chars[1])
    add("SHIFT", key, chars[2])
  end
  return typed
end

--- Chords of the keys that a menu waiting for a key can take for an answer: characters, CTRL+letters and the keys that
--- edit text or move in it. Modifiers alone, the mouse and the function keys are none of these.
--- @return string[]
function Bind.answer_chords()
  local chords = { "CTRL + BRACKETLEFT", "SHIFT + TAB", "SHIFT + SPACE", "RETURN", "SHIFT + RETURN" }
  for _, key in ipairs({ "LEFT", "RIGHT", "UP", "DOWN" }) do
    chords[#chords + 1] = key
    chords[#chords + 1] = "SHIFT + " .. key
  end
  for _, key in ipairs({ "BACKSPACE", "DELETE", "HOME", "END", "PAGE_UP", "PAGE_DOWN" }) do
    chords[#chords + 1] = key
  end
  for _, typed in ipairs(Bind.typed_characters()) do
    chords[#chords + 1] = typed.chord
    if typed.mods == "" and typed.key:match("^%a$") then chords[#chords + 1] = "CTRL + " .. typed.key end
  end
  return chords
end

-- The names Hyprland takes for each modifier.
local MODIFIERS = {
  SHIFT = "SHIFT",
  SHIFT_L = "SHIFT",
  SHIFT_R = "SHIFT",
  CTRL = "CTRL",
  CTRL_L = "CTRL",
  CTRL_R = "CTRL",
  CONTROL = "CTRL",
  CONTROL_L = "CTRL",
  CONTROL_R = "CTRL",
  ALT = "ALT",
  ALT_L = "ALT",
  ALT_R = "ALT",
  MOD1 = "ALT",
  SUPER = "SUPER",
  SUPER_L = "SUPER",
  SUPER_R = "SUPER",
  WIN = "SUPER",
  LOGO = "SUPER",
  META = "SUPER",
  MOD4 = "SUPER",
  CAPS = "CAPS",
  MOD2 = "MOD2",
  MOD3 = "MOD3",
  MOD5 = "MOD5",
}

-- Second names of keys.
local KEY_ALIASES = {
  QUOTERIGHT = "APOSTROPHE",
  QUOTELEFT = "GRAVE",
  PRIOR = "PAGE_UP",
  SUNPAGEUP = "PAGE_UP",
  NEXT = "PAGE_DOWN",
  SUNPAGEDOWN = "PAGE_DOWN",
}

-- Names of the keycodes from 9 on, and from 110 on, by their place on a US keyboard.
local KEYS_FROM_9 = "ESCAPE 1 2 3 4 5 6 7 8 9 0 MINUS EQUAL BACKSPACE TAB Q W E R T Y U I O P BRACKETLEFT BRACKETRIGHT"
  .. " RETURN CONTROL_L A S D F G H J K L SEMICOLON APOSTROPHE GRAVE SHIFT_L BACKSLASH Z X C V B N M COMMA PERIOD SLASH"
local KEYS_FROM_110 = "HOME UP PAGE_UP LEFT RIGHT END DOWN PAGE_DOWN INSERT DELETE"

for first_code, names in pairs({ [9] = KEYS_FROM_9, [65] = "SPACE", [110] = KEYS_FROM_110 }) do
  local code = first_code
  for name in names:gmatch("%S+") do
    KEY_ALIASES["CODE:" .. code] = name
    code = code + 1
  end
end
-- The keysym of a character is its number in ASCII, and a bind can have it as `0x61` or `U0061`.
for _, typed in ipairs(Bind.typed_characters()) do
  if typed.mods == "" and typed.key ~= "TAB" then
    KEY_ALIASES[("0X%X"):format(typed.char:byte())] = typed.key
    KEY_ALIASES[("U%04X"):format(typed.char:byte())] = typed.key
  end
end

--- Spell a chord one way, whatever its case, spacing, modifier order and choice of names.
--- @param chord string
--- @return string normalized
--- @return string key  the same without its modifiers
function Bind.normalized(chord)
  local mods, keys, seen = {}, {}, {}
  for name in chord:upper():gmatch("[^%s+]+") do
    local mod = MODIFIERS[name]
    if not mod then
      keys[#keys + 1] = KEY_ALIASES[name] or name
    elseif not seen[mod] then
      seen[mod] = true
      mods[#mods + 1] = mod
    end
  end
  table.sort(mods)
  local key = table.concat(keys, "+")
  mods[#mods + 1] = key
  return table.concat(mods, "+"), key
end

--- @param row table  a bind row; without a description its options can be in the third place
--- @return HL.BindOptions|nil
local function options_of(row)
  if row[4] == nil and type(row[3]) == "table" then return row[3] end
  return row[4]
end

--- Return a test for the chords that these rows bind.
--- @param rows table[]
--- @return fun(chord: string): boolean
function Bind.chords_of(rows)
  local chords, keys_with_any_mods = {}, {}
  for _, row in ipairs(rows) do
    local opts = options_of(row)
    for _, chord in ipairs(as_list(row[1])) do
      local normalized, key = Bind.normalized(chord)
      chords[normalized] = true
      if opts and opts.ignore_mods then keys_with_any_mods[key] = true end
    end
  end
  return function(chord)
    local normalized, key = Bind.normalized(chord)
    return chords[normalized] == true or keys_with_any_mods[key] == true
  end
end

-- ── Binding ───────────────────────────────────────────────────────────────────

--- Options for a bind that leaves its submap (exit vim, Back).
--- Before 0.57 it runs on key-up. On key-down the same press fires the bind it lands on (the global LEADER+V
--- re-enters vim), and the key-up reaches the next submap's release catchall. On 0.57 neither happens, while a
--- key-up bind lets its key-down reach the app and is shadowed once another key is let go first, so it never fires.
--- @return HL.BindOptions|nil
function Bind.leave_submap_opts()
  if KEYBINDS_V2 then return nil end
  return { release = true }
end

--- @param keys   string|string[]
--- @param action HL.Dispatcher|function
--- @param desc   string|HL.BindOptions|nil
--- @param opts   HL.BindOptions|nil
function Bind.key(keys, action, desc, opts)
  if type(desc) == "table" and opts == nil then
    opts = desc
    desc = nil
  end

  opts = opts or {}

  if desc then
    opts.desc = desc --[[@as string]]
  end

  for _, key in ipairs(as_list(keys)) do
    hl.bind(key, action, opts)
  end
end

--- @param keys   string|string[]
--- @param action HL.Dispatcher|function
--- @param desc   string|HL.BindOptions|nil
--- @param opts   HL.BindOptions|nil
function Bind.leader_key(keys, action, desc, opts)
  local prefixed = {}
  for _, k in ipairs(as_list(keys)) do
    table.insert(prefixed, with_prefix(Bind.leader, k))
  end
  Bind.key(prefixed, action, desc, opts)
end

--- @param rows     { [1]: string|string[], [2]: any, [3]: string|HL.BindOptions|nil, [4]: HL.BindOptions|nil }[]
--- @param defaults HL.BindOptions|nil
function Bind.keys(rows, defaults)
  for _, row in ipairs(rows or {}) do
    local desc, row_opts = row[3], row[4]
    if type(desc) == "table" and row_opts == nil then
      row_opts = desc
      desc = nil
    end
    local opts = {}
    for k, v in pairs(defaults or {}) do
      opts[k] = v
    end
    for k, v in pairs(row_opts or {}) do
      opts[k] = v
    end
    Bind.key(row[1], row[2], desc, opts)
  end
end

---Pass the key through to the active window unchanged.
---@return fun()
function Bind.pass()
  return function() hl.dispatch(hl.dsp.pass({ window = "active" })) end
end

return Bind
