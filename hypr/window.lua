-- hypr/window.lua
-- Window-state queries: class detection, terminal routing.

--- @class HyprVimWindow
local Window = {}

---Window classes treated as terminals: they receive raw vim keys instead of GUI shortcuts.
---Overridden by `Window.init` if `Config.terminal_classes` is provided.
---@type table<string, true>
local TERM_CLASSES = {
  kitty = true,
  Alacritty = true,
  foot = true,
  footclient = true,
  wezterm = true,
  ["com.mitchellh.ghostty"] = true,
  XTerm = true,
  ["org.wezfurlong.wezterm"] = true,
}

---Terminal programs that own windows, as `/proc/<pid>/comm` names them: the kernel keeps 15 characters. Clients such as
---footclient and the gnome-terminal command are left out, because their server owns the window.
---@type table<string, true>
local TERM_PROGRAMS = {
  alacritty = true,
  contour = true,
  ["cool-retro-term"] = true,
  ["deepin-terminal"] = true,
  foot = true,
  ghostty = true,
  ["gnome-terminal-"] = true, -- gnome-terminal-server
  kgx = true,
  kitty = true,
  konsole = true,
  lxterminal = true,
  ["mate-terminal"] = true,
  ptyxis = true,
  qterminal = true,
  rio = true,
  urxvt = true,
  urxvtd = true,
  ["wezterm-gui"] = true,
  ["xfce4-terminal"] = true,
  xterm = true,
}

---The same programs as Nix runs them when wrapped: `.<name>-wrapped`, cut like any other name.
---@type table<string, true>
local WRAPPED_TERM_PROGRAMS = {}
for name in pairs(TERM_PROGRAMS) do
  WRAPPED_TERM_PROGRAMS[("." .. name .. "-wrapped"):sub(1, 15)] = true
end

---Whether the process is a terminal program. It runs on key presses, so it reads one small file and starts nothing.
---@param pid integer|nil
---@return boolean
local function is_terminal_program(pid)
  if not pid or pid <= 0 then return false end
  local file = io.open("/proc/" .. pid .. "/comm", "r")
  if not file then return false end
  local name = file:read("*l") or ""
  file:close()
  return TERM_PROGRAMS[name] == true or WRAPPED_TERM_PROGRAMS[name] == true
end

---Merge config into the window module. Called once at startup.
---@param Config { terminal_classes?: string[] }|nil
function Window.init(Config)
  if Config and Config.terminal_classes then
    TERM_CLASSES = {}
    for _, cls in ipairs(Config.terminal_classes) do
      TERM_CLASSES[cls] = true
    end
  end
end

---Whether a window is a terminal: by its class, or by its program, which a class of the user's own does not change.
---Needs no `hl`, so that scripts can ask as well.
---@param class string|nil
---@param pid integer|nil
---@return boolean
function Window.is_terminal_window(class, pid) return TERM_CLASSES[class] == true or is_terminal_program(pid) end

---Return true if the currently active window is a terminal emulator.
---@return boolean
function Window.is_terminal()
  local win = hl.get_active_window()
  return win ~= nil and Window.is_terminal_window(win.class, win.pid)
end

return Window
