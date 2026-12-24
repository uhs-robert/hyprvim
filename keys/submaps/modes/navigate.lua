-- keys/submaps/modes/navigate.lua
-- NAVIGATE, NAV-VISUAL and their g-motions: file explorers, menus and dropdowns.
--
-- Copy, cut and paste send the plain shortcuts instead of going through registers: those hold text, and writing it back
-- would replace the files on the clipboard.

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local Bind = require("hyprvim.lib.bind") ---@class HyprVimBindLib
local Clipboard = require("hyprvim.lib.clipboard") ---@class Clipboard
local vim = require("hyprvim.vim") ---@class Vim
local wk = require("hyprvim.whichkey") ---@class WhichKey
local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local common = require("hyprvim.keys.submaps.common")

local cc = vim.count.clear_then_fn
local navigate = Submap.switch("NAVIGATE")

---Send a key [count] times. Not a VimMotion key, which a terminal would receive as a raw letter.
---@param mods string
---@param key  string
---@return fun()
local function move(mods, key)
  return function() vim.motion.send(key, { shortcut = { mods, key }, force_gui = true }) end
end

---Send a shortcut exactly once. A shortcut sent from the bind itself stays down until the key is let go, and the app
---would repeat it: a held `d` would trash one file after another. The timer runs outside the bind and, unlike a trip
---through hyprctl, before the next key press can move the selection.
---@param mods string
---@param key  string
local function send_once(mods, key)
  local win = hl.get_active_window()
  -- By address, because the focus can move before the timer runs.
  local target = win and ("address:" .. win.address)
  hl.timer(function() Hypr.send(mods, key, target) end, { timeout = 1, type = "oneshot" })
end

-- ── File actions ──────────────────────────────────────────────────────────────

---Copy or cut the selected files; the clipboard then has to survive vim exit.
---@param key "C"|"X"
---@return fun()
local function take_files(key)
  return cc(function()
    send_once("CTRL", key)
    Clipboard.drop_pre_vim()
    navigate()
  end)
end

local paste_files = cc(function()
  send_once("CTRL", "V")
  navigate()
end)

local trash_files = cc(function()
  send_once("", "Delete")
  navigate()
end)

local parent_folder = cc(function() send_once("ALT", "Up") end)

---Open a text field with a shortcut and type in it.
---@param mods string
---@param key  string
---@return fun()
local function type_into(mods, key)
  return cc(function()
    Submap.enter("INSERT")
    send_once(mods, key)
  end)
end

-- ── Helpers ───────────────────────────────────────────────────────────────────

---Let the app have the pressed key itself.
local function pass()
  vim.count.clear()
  return { pass_event = true }
end

local function escape()
  wk.close()
  return pass()
end

---`0` only continues a count: there is no line to go to the start of.
local function count_zero()
  if vim.count.peek() ~= "" then vim.count.append(0) end
end

---@param after string  submap to enter once the mark is set or jumped to
---@param enter fun()
---@return fun()
local function mark(after, enter)
  return cc(function()
    vim.marks.set_after(after)
    enter()
  end)
end

-- stylua: ignore start
local ACTION_ROWS = {
  { "y", take_files("C"), "Copy files"    },
  { "x", take_files("X"), "Cut files"     },
  { "p", paste_files,     "Paste files"   },
  { "d", trash_files,     "Move to trash" },
}
-- stylua: ignore end

---Motion, count and action rows shared by NAVIGATE and NAV-VISUAL.
---@param mods string  "SHIFT" extends the selection
---@param goto_submap string  submap behind `g`
---@return table[]
local function shared_rows(mods, goto_submap)
  -- stylua: ignore start
  local rows = {
    { "h",         move(mods, "Left"),      "Left",      held },
    { "j",         move(mods, "Down"),      "Down",      held },
    { "k",         move(mods, "Up"),        "Up",        held },
    { "l",         move(mods, "Right"),     "Right",     held },
    { "CTRL + d",  move(mods, "Page_Down"), "Page down" },
    { "CTRL + u",  move(mods, "Page_Up"),   "Page up",   held },
    { "g",         Submap.switch(goto_submap), "+Goto" },
    { "SHIFT + g", cc(move(mods, "End")),   "Last item" },
    { "0",         count_zero },
    table.unpack(ACTION_ROWS),
  }
  -- stylua: ignore end
  for i = 1, 9 do
    rows[#rows + 1] = { tostring(i), function() vim.count.append(i) end }
  end
  for _, row in ipairs(common.footer()) do
    rows[#rows + 1] = row
  end
  return rows
end

---Define the submap behind `g`.
---@param name   string
---@param parent string  submap to return to
---@param mods   string
local function define_goto(name, parent, mods)
  Submap.define({
    name = name,
    kind = "navigate",
    operator = true,
    escape = parent,
    catchall = "stay",
    binds = {
      {
        "g",
        function()
          send_once(mods, "Home")
          Submap.enter(parent)
        end,
        "First item",
      },
      table.unpack(common.footer()),
    },
  }).setup()
end

-- ---------------------------------------------------------------------------
-- NAVIGATE
-- ---------------------------------------------------------------------------

Submap.define({
  name = "NAVIGATE",
  kind = "navigate",
  sticky = true,
  escape = false,
  catchall = "stay",
  on_enter = function(ctx)
    vim.count.clear()
    vim.registers.clear_pending()
    -- A value left by an earlier session must not replace the files now on the clipboard.
    if ctx.from == "reset" then Clipboard.drop_pre_vim() end
  end,
  on_exit = function() vim.count.clear() end,
  binds = function()
    local rows = shared_rows("", "NAV-GOTO")
    -- stylua: ignore start
    local own_rows = {
      { "v",                 Submap.switch("NAV-VISUAL"), "+Select"          },
      { "RETURN",            pass,                        "Open"             },
      { "MINUS",             parent_folder,               "Parent folder"    },
      { "BackSpace",         parent_folder                                   },
      { "r",                 type_into("", "F2"),         "Rename"           },
      { "SLASH",             type_into("CTRL", "F"),      "Search"           },
      { "i",                 cc(Submap.switch("INSERT")), "Insert mode"      },
      { "TAB",               pass                                            },
      { "SHIFT + TAB",       pass                                            },
      { "M",          mark("NAVIGATE", function() vim.marks.enter_set() end),  "+Set-Mark"        },
      { "APOSTROPHE", mark("NAVIGATE", function() vim.marks.enter_jump() end), "+Marks"           },
      { "GRAVE",      mark("reset", function() vim.marks.enter_jump() end),    "+Marks then exit" },
      { "SHIFT + SEMICOLON", cc(vim.command.prompt),      "Command mode (:)" },
      { "ESCAPE",            escape,                      "Escape"           },
    }
    -- stylua: ignore end
    for _, row in ipairs(own_rows) do
      rows[#rows + 1] = row
    end
    return rows
  end,
}).setup()

define_goto("NAV-GOTO", "NAVIGATE", "")

-- ---------------------------------------------------------------------------
-- NAV-VISUAL
-- ---------------------------------------------------------------------------

Submap.define({
  name = "NAV-VISUAL",
  kind = "navigate",
  sticky = true,
  escape = "NAVIGATE",
  catchall = "stay",
  on_enter = function() vim.count.clear() end,
  binds = function()
    local rows = shared_rows("SHIFT", "NAV-VISUAL-GOTO")
    rows[#rows + 1] = { "v", navigate, "Stop selecting" }
    return rows
  end,
}).setup()

define_goto("NAV-VISUAL-GOTO", "NAV-VISUAL", "SHIFT")
