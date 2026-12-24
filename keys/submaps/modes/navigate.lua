-- keys/submaps/modes/navigate.lua
-- NAVIGATE, its two selecting modes NAV-VISUAL (`v`) and NAV-SELECT (Space), and their g-motions: file explorers, menus
-- and dropdowns.
--
-- Copy, cut and paste send the plain shortcuts instead of going through registers: those hold text, and writing it back
-- would replace the files on the clipboard.

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local Bind = require("hyprvim.lib.bind") ---@class HyprVimBindLib
local App = require("hyprvim.hypr.app") ---@class HyprVimApp
local Clipboard = require("hyprvim.lib.clipboard") ---@class Clipboard
local vim = require("hyprvim.vim") ---@class Vim
local wk = require("hyprvim.whichkey") ---@class WhichKey
local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local common = require("hyprvim.keys.submaps.common")

local cc = vim.count.clear_then_fn
local navigate = Submap.switch("NAVIGATE")

---Shortcuts waiting for their timer, oldest first.
---@type fun()[]
local waiting = {}

---Send a shortcut from a timer, after every shortcut queued before it. A shortcut sent from the bind itself stays down
---until the key is let go, and the app would repeat it: a held `d` would trash one file after another.
---@param mods string
---@param key  string
---@param n    integer|nil  defaults to 1
local function send_queued(mods, key, n)
  local win = hl.get_active_window()
  -- By address, because the focus can move before the timer runs.
  local target = win and ("address:" .. win.address)
  waiting[#waiting + 1] = function()
    for _ = 1, n or 1 do
      Hypr.send(mods, key, target)
    end
  end
  -- Each timer sends the oldest shortcut, not its own, so the order holds whichever timer runs first.
  hl.timer(function() table.remove(waiting, 1)() end, { timeout = 1, type = "oneshot" })
end

---Window whose item under the cursor may be unselected, so that Space has to toggle it. A plain or Shift motion selects
---the item it lands on, and Space then only has to keep it.
---@type string|nil
local toggling_in = nil

---@return string|nil
local function focused_address()
  local win = hl.get_active_window()
  return win and win.address
end

---Send a motion [count] times. A single plain one goes out at once, so that the app repeats it while its key is held,
---unless it would overtake a waiting shortcut: `d` has to act on the file selected when it was pressed. With a modifier
---the app would repeat the bare key and drop the selection, so those binds repeat instead.
---@param mods string
---@param key  string
---@param send_now? fun(): table|nil  how a single plain motion goes out
---@return fun(): table|nil
local function move(mods, key, send_now)
  return function()
    local n = vim.count.get()
    if mods ~= "CTRL" then toggling_in = nil end
    if mods ~= "" or n > 1 or #waiting > 0 then return send_queued(mods, key, n) end
    if send_now then return send_now() end
    Hypr.send(mods, key)
  end
end

-- ── File actions ──────────────────────────────────────────────────────────────

---Copy or cut the selected files; the clipboard then has to survive vim exit.
---@param key "C"|"X"
---@return fun()
local function take_files(key)
  return cc(function()
    send_queued("CTRL", key)
    Clipboard.drop_pre_vim()
    navigate()
  end)
end

local paste_files = cc(function()
  toggling_in = nil -- the app selects the pasted files
  send_queued("CTRL", "V")
  navigate()
end)

local trash_files = cc(function()
  send_queued("", "Delete")
  navigate()
end)

local parent_folder = cc(function()
  toggling_in = nil
  send_queued("ALT", "Up")
end)

---Queued like the file keys: once per press, and never before an earlier motion.
local open_item = cc(function()
  toggling_in = nil
  send_queued("", "Return")
end)

---Toggle the item under the cursor and move on, keeping the rest of the selection.
local select_item = cc(function()
  local address = focused_address()
  if toggling_in == address then send_queued("CTRL", "Space") end
  send_queued("CTRL", "Down")
  toggling_in = address
  Submap.enter("NAV-SELECT")
end)

---Pick an action by app: files and folders in an explorer, menus and dialogs elsewhere.
---@param in_explorer fun(): table|nil
---@param elsewhere fun(): table|nil
---@return fun(): table|nil
local function by_app(in_explorer, elsewhere)
  return function() return (App.is_navigate() and in_explorer or elsewhere)() end
end

---Open a text field with a shortcut and type in it.
---@param mods string
---@param key  string
---@return fun()
local function type_into(mods, key)
  return cc(function()
    Submap.enter("INSERT")
    send_queued(mods, key)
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
  toggling_in = focused_address() -- the app may drop the selection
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

---Motion, count and action rows shared by NAVIGATE, NAV-VISUAL and NAV-SELECT.
---@param mods string  "SHIFT" extends the selection, "CTRL" leaves it alone
---@param goto_submap string  submap behind `g`
---@return table[]
local function shared_rows(mods, goto_submap)
  local opts = mods ~= "" and { repeating = true } or nil
  -- stylua: ignore start
  local rows = {
    { "j",         move(mods, "Down"),        "Down",      opts },
    { "k",         move(mods, "Up"),          "Up",        opts },
    -- A plain arrow key is passed on: the app would miss the key-up of a sent one.
    { "LEFT",      move(mods, "Left", pass),  nil,         opts },
    { "DOWN",      move(mods, "Down", pass),  nil,         opts },
    { "UP",        move(mods, "Up", pass),    nil,         opts },
    { "RIGHT",     move(mods, "Right", pass), nil,         opts },
    { "CTRL + d",  move(mods, "Page_Down"),   "Page down", opts },
    { "CTRL + u",  move(mods, "Page_Up"),     "Page up",   opts },
    { "g",         Submap.switch(goto_submap), "+Goto" },
    { "SHIFT + g", cc(move(mods, "End")),     "Last item" },
    { "0",         count_zero },
    { "SHIFT + SLASH", wk.toggle },
    table.unpack(ACTION_ROWS),
  }
  -- stylua: ignore end
  for i = 1, 9 do
    rows[#rows + 1] = { tostring(i), function() vim.count.append(i) end }
  end
  for _, row in ipairs(common.exit_rows()) do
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
          move(mods, "Home")()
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
    if ctx.from == "reset" then
      Clipboard.drop_pre_vim()
      toggling_in = nil
    end
  end,
  on_exit = function() vim.count.clear() end,
  binds = function()
    local rows = shared_rows("", "NAV-GOTO")
    -- stylua: ignore start
    local own_rows = {
      { "h", by_app(parent_folder, move("", "Left")),     "Parent folder (Left in menus)" },
      { "l", by_app(open_item, move("", "Right")),        "Open (Right in menus)" },
      { "SPACE", by_app(select_item, pass),               "Select one (Space in menus)" },
      { "v",                 Submap.switch("NAV-VISUAL"), "+Select range"    },
      { "RETURN",            open_item,                   "Open"             },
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
-- NAV-VISUAL and NAV-SELECT
-- ---------------------------------------------------------------------------

---Define a mode that keeps a selection while moving. A file key or Escape ends it.
---@param name string
---@param mods string  modifier that keeps the selection
---@param own_rows table[]
local function define_selecting(name, mods, own_rows)
  local goto_submap = name .. "-GOTO"
  Submap.define({
    name = name,
    kind = "navigate",
    sticky = true,
    escape = "NAVIGATE",
    catchall = "stay",
    on_enter = function() vim.count.clear() end,
    binds = function()
      local rows = shared_rows(mods, goto_submap)
      rows[#rows + 1] = { "h", move(mods, "Left"), "Left", { repeating = true } }
      rows[#rows + 1] = { "l", move(mods, "Right"), "Right", { repeating = true } }
      for _, row in ipairs(own_rows) do
        rows[#rows + 1] = row
      end
      return rows
    end,
  }).setup()
  define_goto(goto_submap, name, mods)
end

define_selecting("NAV-VISUAL", "SHIFT", { { "v", navigate, "Stop selecting" }, { "SPACE", wk.toggle } })
define_selecting("NAV-SELECT", "CTRL", { { "SPACE", select_item, "Select or deselect one" } })
