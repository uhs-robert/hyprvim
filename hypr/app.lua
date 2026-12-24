-- hypr/app.lua
-- Per-app setting: how much HyprVim takes over in a window class, and which mode suits it.

--- @class HyprVimApp
local App = {}

--- @class HyprVimAppPolicy
--- @field use  "off"|"manual"
--- @field mode "normal"|"navigate"

---@type HyprVimAppPolicy
local DEFAULT_POLICY = { use = "manual", mode = "normal" }

local KNOWN_VALUES = {
  use = { off = true, manual = true },
  mode = { normal = true, navigate = true },
}

---@type table<string, HyprVimAppPolicy>
local policies = {}

---Turn one `apps` entry into a policy; a value it does not know keeps the built-in one for the class.
---@param class string
---@param entry HyprVimAppEntry
---@param built_in HyprVimAppEntry|nil
---@param problems string[]  collects one line per unknown value
---@return HyprVimAppPolicy
local function to_policy(class, entry, built_in, problems)
  local policy = {}
  for field, default in pairs(DEFAULT_POLICY) do
    policy[field] = built_in and built_in[field] or default
  end

  if type(entry) ~= "table" then entry = { use = entry } end
  for field, value in pairs(entry) do
    if KNOWN_VALUES[field] and KNOWN_VALUES[field][value] then
      policy[field] = value
    else
      problems[#problems + 1] = string.format("apps[%q]: unknown %s %q", class, tostring(field), tostring(value))
    end
  end
  return policy
end

---Read `config.apps`. Called once at startup.
---@param Config HyprVimConfigModule
---@return string[] problems  one line per unknown value
function App.init(Config)
  policies = {}
  local problems = {}
  for class, entry in pairs(Config.apps or {}) do
    policies[class] = to_policy(class, entry, Config.defaults.apps[class], problems)
  end
  table.sort(problems)
  return problems
end

---Policy of the focused window, or nil when no window has the focus.
---@return HyprVimAppPolicy|nil
function App.focused()
  local win = hl.get_active_window()
  return win and (policies[win.class] or DEFAULT_POLICY)
end

---Whether the focused app is set to keep its keys to itself.
---@return boolean
function App.is_off()
  local policy = App.focused()
  return policy ~= nil and policy.use == "off"
end

---Whether the focused app is set to `navigate`, as file explorers are.
---@return boolean
function App.is_navigate()
  local policy = App.focused()
  return policy ~= nil and policy.mode == "navigate"
end

return App
