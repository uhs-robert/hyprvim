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

-- The keypad keys with two names, from 7, 8, 9 down to 0 and the point.
local KEYPAD_WITHOUT_NUM_LOCK = "KP_HOME KP_UP KP_PAGE_UP KP_LEFT KP_BEGIN KP_RIGHT KP_END KP_DOWN KP_PAGE_DOWN KP_INSERT"
  .. " KP_DELETE"
local KEYPAD_WITH_NUM_LOCK = "KP_7 KP_8 KP_9 KP_4 KP_5 KP_6 KP_1 KP_2 KP_3 KP_0 KP_DECIMAL"
local KEYPAD_OPERATORS = "KP_MULTIPLY KP_SUBTRACT KP_ADD KP_ENTER KP_DIVIDE"
local FUNCTION_KEYS = "F1 F2 F3 F4 F5 F6 F7 F8 F9 F10 F11 F12"
-- Hyprland 0.57 goes by the names without Num Lock even when it is on. A keyboard layout can have only the others.
local KEYPAD = KEYPAD_WITHOUT_NUM_LOCK .. " " .. KEYPAD_WITH_NUM_LOCK .. " " .. KEYPAD_OPERATORS

--- Chords of the keys that a menu waiting for a key can take for an answer: characters, CTRL+letters, the keys that edit
--- text or move in it, the keypad and the function keys. Modifiers alone and the mouse are none of these.
--- @return string[]
function Bind.answer_chords()
  local chords = { "CTRL + BRACKETLEFT", "SHIFT + TAB", "SHIFT + SPACE", "RETURN", "SHIFT + RETURN" }
  for _, key in ipairs({ "LEFT", "RIGHT", "UP", "DOWN" }) do
    chords[#chords + 1] = key
    chords[#chords + 1] = "SHIFT + " .. key
  end
  for key in ("BACKSPACE INSERT DELETE HOME END PAGE_UP PAGE_DOWN " .. FUNCTION_KEYS .. " " .. KEYPAD):gmatch("%S+") do
    chords[#chords + 1] = key
  end
  for _, typed in ipairs(Bind.typed_characters()) do
    chords[#chords + 1] = typed.chord
    if typed.mods == "" and typed.key:match("^%a$") then chords[#chords + 1] = "CTRL + " .. typed.key end
  end
  return chords
end

-- The names Hyprland takes for each modifier. Those with a side match only that key.
local MODIFIERS = {
  SHIFT = "SHIFT",
  SHIFT_L = "SHIFT_L",
  SHIFT_R = "SHIFT_R",
  CTRL = "CTRL",
  CTRL_L = "CTRL_L",
  CTRL_R = "CTRL_R",
  CONTROL = "CTRL",
  CONTROL_L = "CTRL_L",
  CONTROL_R = "CTRL_R",
  ALT = "ALT",
  ALT_L = "ALT_L",
  ALT_R = "ALT_R",
  MOD1 = "ALT",
  SUPER = "SUPER",
  SUPER_L = "SUPER_L",
  SUPER_R = "SUPER_R",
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
  KP_PRIOR = "KP_PAGE_UP",
  KP_NEXT = "KP_PAGE_DOWN",
}

-- Names of the keycodes by their place on a US keyboard. Those of the keypad depend on Num Lock.
local KEY_OF_CODE, NUM_LOCK_KEY_OF_CODE = {}, {}

---@param key_of_code table<string, string>
---@param names string
---@param codes string  the code of each name; a name without one has the next after the last
local function name_codes(key_of_code, names, codes)
  local next_code, code = codes:gmatch("%d+"), 0
  for name in names:gmatch("%S+") do
    local given = next_code()
    code = given and tonumber(given) or code + 1
    key_of_code["CODE:" .. code] = name
  end
end

name_codes(
  KEY_OF_CODE,
  "ESCAPE 1 2 3 4 5 6 7 8 9 0 MINUS EQUAL BACKSPACE TAB Q W E R T Y U I O P BRACKETLEFT BRACKETRIGHT RETURN",
  "9"
)
name_codes(KEY_OF_CODE, "A S D F G H J K L SEMICOLON APOSTROPHE GRAVE", "38")
name_codes(KEY_OF_CODE, "BACKSLASH Z X C V B N M COMMA PERIOD SLASH", "51")
name_codes(KEY_OF_CODE, "SPACE", "65")
name_codes(KEY_OF_CODE, "HOME UP PAGE_UP LEFT RIGHT END DOWN PAGE_DOWN INSERT DELETE", "110")
name_codes(KEY_OF_CODE, FUNCTION_KEYS, "67 68 69 70 71 72 73 74 75 76 95 96")
name_codes(KEY_OF_CODE, KEYPAD_OPERATORS, "63 82 86 104 106")
local KEYPAD_CODES = "79 80 81 83 84 85 87 88 89 90 91"
name_codes(KEY_OF_CODE, KEYPAD_WITHOUT_NUM_LOCK, KEYPAD_CODES)
name_codes(NUM_LOCK_KEY_OF_CODE, KEYPAD_WITH_NUM_LOCK, KEYPAD_CODES)

-- The keysym of a character is its number in ASCII, and a bind can have it as `0x61` or `U0061`.
local KEY_OF_NUMBER = {}
for _, typed in ipairs(Bind.typed_characters()) do
  if typed.mods == "" and typed.key ~= "TAB" then KEY_OF_NUMBER[typed.char:byte()] = typed.key end
end

---@param name string  in capitals
---@return string
local function key_named(name)
  local digits = name:match("^0X(%x+)$") or name:match("^U(%x+)$")
  local number = digits and tonumber(digits, 16)
  if number then return KEY_OF_NUMBER[number] or ("0X%X"):format(number) end
  return KEY_ALIASES[name] or name
end

--- Spell a chord one way, whatever its case, spacing, modifier order and choice of names. A keycode stays as it is: its
--- key depends on the layout.
--- @param chord string
--- @return string normalized
--- @return string key  the same without its modifiers
function Bind.normalized(chord)
  local mods, keys, seen = {}, {}, {}
  for name in chord:upper():gmatch("[^%s+]+") do
    local mod = MODIFIERS[name]
    if not mod then
      keys[#keys + 1] = key_named(name)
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

--- @param rows table[]
--- @param visit fun(chord: string, covers_any_mods: boolean)
local function each_chord(rows, visit)
  for _, row in ipairs(rows) do
    local opts = options_of(row)
    for _, chord in ipairs(as_list(row[1])) do
      visit(chord, opts ~= nil and opts.ignore_mods == true)
    end
  end
end

--- Return a test for the chords that these rows bind, in any spelling.
--- @param rows table[]
--- @return fun(chord: string): boolean
function Bind.chords_of(rows)
  local chords, keys_with_any_mods = {}, {}
  each_chord(rows, function(chord, covers_any_mods)
    local normalized, key = Bind.normalized(chord)
    chords[normalized] = true
    local has_side = normalized:find("_[LR]%+") ~= nil
    if covers_any_mods and not has_side then keys_with_any_mods[key] = true end
  end)
  return function(chord)
    local normalized, key = Bind.normalized(chord)
    return chords[normalized] == true or keys_with_any_mods[key] == true
  end
end

--- The chords of `answer_chords` that these rows leave free. A keycode takes the key that a US keyboard has there. A
--- modifier with a side takes only that side, and the chord comes back with the other one.
--- @param rows table[]
--- @return string[]
function Bind.free_answer_chords(rows)
  local named_rows = {}
  each_chord(rows, function(chord, covers_any_mods)
    for _, key_of_code in ipairs({ KEY_OF_CODE, NUM_LOCK_KEY_OF_CODE }) do
      local named = chord:gsub("[^%s+]+", function(name) return key_of_code[name:upper()] end)
      named_rows[#named_rows + 1] = { named, nil, { ignore_mods = covers_any_mods } }
    end
  end)
  local is_taken = Bind.chords_of(named_rows)

  local free = {}
  for _, chord in ipairs(Bind.answer_chords()) do
    local mod, key = chord:match("^(%u+) %+ (.+)$")
    local has_left = mod ~= nil and is_taken(mod .. "_L + " .. key)
    local has_right = mod ~= nil and is_taken(mod .. "_R + " .. key)
    if not is_taken(chord) then
      if not has_left and not has_right then
        free[#free + 1] = chord
      elseif KEYBINDS_V2 and has_left ~= has_right then
        -- Before 0.57 a modifier with a side is a key like any other, and nothing can be bound to the other side alone.
        free[#free + 1] = mod .. (has_left and "_R + " or "_L + ") .. key
      end
    end
  end
  return free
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
