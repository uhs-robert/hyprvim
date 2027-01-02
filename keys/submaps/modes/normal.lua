-- keys/submaps/modes/normal.lua

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local Bind = require("hyprvim.lib.bind") ---@class HyprVimBindLib
local vim = require("hyprvim.vim") ---@class Vim
local wk = require("hyprvim.whichkey") ---@class WhichKey
local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local common = require("hyprvim.keys.submaps.common")

local LEADER, ACT, EXIT = common.keys()

local send = Hypr.send
local cc = vim.count.clear_then_fn
local vm = vim.motion.action
local SEL = vim.motion.shortcuts.SELECT

---Send a `{mods, key}` pair [count] times via send_batch (20ms spacing).
---@param pair {[1]: {[1]: string, [2]: string}, [2]: {[1]: string, [2]: string}}
local function send_all_n(pair)
  local cmds = {}
  for _ = 1, vim.count.get() do
    cmds[#cmds + 1] = pair[1]
    cmds[#cmds + 1] = pair[2]
  end
  Hypr.send_batch(cmds)
end

---Open a line and enter INSERT. Does nothing in a file explorer's text field, where Return confirms a rename dialog.
---@param keys {[1]: string, [2]: string}[]
local function open_line(keys)
  if Submap.is_in_explorer_field() then return vim.count.clear() end
  Hypr.send_batch(keys, nil, function() Submap.enter("INSERT") end)
end

-- ── Marks ─────────────────────────────────────────────────────────────────────
-- stylua: ignore start
local function set_mark()  vim.marks.set_after("NORMAL") Submap.enter("SET-MARK") end
local function jump_mark() vim.marks.set_after("NORMAL") vim.marks.enter_jump() end
local function goto_mark() vim.marks.set_after("reset", "NORMAL") vim.marks.enter_jump() end

-- ── Insert mode ───────────────────────────────────────────────────────────────
local function insert_at_cursor() Submap.enter("INSERT") end
local function insert_after()     Submap.enter("INSERT") Hypr.tap("", "RIGHT") end
local function insert_eol()       Submap.enter("INSERT") Hypr.tap("", "END") end
local function insert_bol()       Submap.enter("INSERT") Hypr.tap("", "HOME") end
local function open_below()    open_line({ { "", "END" }, { "", "Return" } }) end
local function open_above()    open_line({ { "", "HOME" }, { "", "Return" }, { "", "Up" } }) end
local function open_below_se() open_line({ { "", "END" }, { "SHIFT", "Return" } }) end
local function open_above_se() open_line({ { "", "HOME" }, { "SHIFT", "Return" }, { "", "Up" } }) end

-- ── Change / delete / paste / indent ─────────────────────────────────────────
local function change_eol()
  vim.count.clear()
  Hypr.send_burst({ SEL.to_eol }, function(command) vim.registers.handle_delete("INSERT", command) end)
end
local function delete_eol()
  vim.count.clear()
  Hypr.send_burst({ SEL.to_eol }, function(command) vim.registers.handle_delete("NORMAL", command) end)
end
local function delete_chars(char)
  local n = vim.count.get()
  local cmds = {}
  for _ = 1, n do cmds[#cmds + 1] = char end
  vim.registers.skip_chars()
  Hypr.send_burst(cmds, function(command) vim.registers.handle_delete("NORMAL", command, true) end)
end
local function delete_before() delete_chars(SEL.prev_char) end
local function delete_under()  delete_chars(SEL.next_char) end
local function paste()         vim.registers.handle_paste("CTRL", "v", "NORMAL", vim.count.get()) end
local function indent_line()   vim.count.clear() Hypr.send_batch({ { "", "HOME" }, { "", "TAB" } }) end
local function unindent_line() vim.count.clear() Hypr.send_batch({ { "", "HOME" }, { "SHIFT", "TAB" } }) end

---@param key string  arrow to send with Ctrl, [count] times
local function ctrl_arrow(key)
  return function()
    local cmds = {}
    for _ = 1, vim.count.get() do
      cmds[#cmds + 1] = { "CTRL", key }
    end
    Hypr.send_burst(cmds)
  end
end

-- ── Misc ──────────────────────────────────────────────────────────────────────
local function line_start()     vim.count.clear() send("", "HOME") end
local function line_end()       vim.count.clear() send("", "END") end
local function last_line()      vim.motion.goto_line("G") end
-- `~` takes no line number: Vim's `5~` swaps the case of five characters.
local function tilde_last_line() vim.count.clear() send("CTRL", "END") end
local function backspace_move() wk.close() vim.motion.send("h") end
local function escape_gui()     vim.count.clear() send("", "ESCAPE") end
local function escape_normal()
  vim.count.clear()
  wk.close()
  vim.find.deactivate()
  -- Pass the real key: a sent Escape loses its key-up while Escape is held, and the app then repeats it forever.
  return { pass_event = true }
end
local function alt_passthrough(key) return cc(function() send("ALT", key) end) end
-- stylua: ignore end

Submap.define({
  name = "NORMAL",
  sticky = true,
  escape = false,
  catchall = "stay",
  on_enter = function(ctx)
    Hypr.note_normal()
    -- A command or a cancelled operator that left its count behind must not repeat the next motion.
    vim.count.clear()
    local Clipboard = require("hyprvim.lib.clipboard") ---@class Clipboard
    if ctx.from == "reset" or not Clipboard.has_pre_vim() then vim.registers.settle(Clipboard.save_pre_vim) end
  end,
  on_exit = function(ctx)
    -- These need the clipboard soon, and would have to wait for the last cut then. Other modes leave a slow app its time.
    local uses_clipboard = { CHANGE = true, YANK = true, DELETE = true, ["R-CHAR"] = true }
    if uses_clipboard[ctx.to] then vim.registers.settle(function() end) end
    local keep = { GOTO = true, CHANGE = true, YANK = true, DELETE = true, ["R-CHAR"] = true }
    if not keep[ctx.to] then vim.count.clear() end
  end,
  binds = function()
    -- stylua: ignore start
    Bind.key("h",          vm("h"),                          "Left")
    Bind.key("j",          vm("j"),                          "Down")
    Bind.key("k",          vm("k"),                          "Up")
    Bind.key("l",          vm("l"),                          "Right")
    Bind.key("SHIFT + h",  vm("0", { clear_count = true }),  "Start of line")
    Bind.key("SHIFT + j",  function() send_all_n({ { "", "HOME" }, { "", "DOWN" } }) end, "Down to next line start", { repeating = true })
    Bind.key("SHIFT + k",  function() send_all_n({ { "CTRL", "UP" },   { "", "HOME" } }) end, "Up to prev line start",   { repeating = true })
    Bind.key("SHIFT + l",  vm("$", { clear_count = true }),  "End of line")
    Bind.key("CTRL + h",   ctrl_arrow("LEFT"), "Ctrl left", { repeating = true })
    Bind.key("CTRL + j",   ctrl_arrow("DOWN"), "Ctrl down", { repeating = true })
    Bind.key("CTRL + k",   ctrl_arrow("UP"), "Ctrl up", { repeating = true })
    Bind.key("CTRL + l",   ctrl_arrow("RIGHT"), "Ctrl right", { repeating = true })
    Bind.key("b",          vm("b"),  "Prev word",        { repeating = true })
    Bind.key("e",          vm("e"),  "Next end of word", { repeating = true })
    Bind.key("w",          vm("w"),  "Next word",        { repeating = true })
    Bind.key("SHIFT + b",  vm("B"),  "Prev WORD",        { repeating = true })
    Bind.key("SHIFT + e",  vm("E"),  "Next end of WORD", { repeating = true })
    Bind.key("SHIFT + w",  vm("W"),  "Next WORD",        { repeating = true })
    Bind.key("CTRL + d",   vm("CTRL + d"), "Scroll down", { repeating = true })
    Bind.key("CTRL + f",   vm("CTRL + f"), "Scroll down", { repeating = true })
    Bind.key("CTRL + e",   vm("CTRL + e"), "Scroll down", { repeating = true })
    Bind.key("CTRL + u",   vm("CTRL + u"), "Scroll up",   { repeating = true })
    Bind.key("CTRL + b",   vm("CTRL + b"), "Scroll up",   { repeating = true })
    Bind.key("CTRL + y",   vm("CTRL + y"), "Scroll up",   { repeating = true })
    Bind.key("SHIFT + BRACKETLEFT",  vm("{"), "Paragraph start", { repeating = true })
    Bind.key("SHIFT + BRACKETRIGHT", vm("}"), "Paragraph end",   { repeating = true })
    Bind.key("u",          vm("u"),        "Undo", { repeating = true })
    Bind.key("CTRL + r",   vm("CTRL + r"), "Redo", { repeating = true })
    -- stylua: ignore end

    for i = 1, 9 do
      local s = tostring(i)
      Bind.key(s, function() vim.count.append(s) end)
    end

    -- stylua: ignore start
    local rows = {
      { "SPACE", wk.toggle, "Toggle WhichKey" },

      -- Mode switches
      { "G",                  Submap.switch("GOTO"),      "+Goto"           },
      { "C",                  Submap.switch("CHANGE"),    "+Change"         },
      { "Y",                  Submap.switch("YANK"),      "+Yank"           },
      { "D",                  Submap.switch("DELETE"),    "+Delete"         },
      { "V",                  Submap.switch("VISUAL"),    "+Visual"         },
      { "SHIFT + V",          Submap.switch("V-LINE"),    "+V-Line"         },
      { "SHIFT + APOSTROPHE", function() vim.registers.enter_registers() end, "+Registers" },
      { "M",          set_mark,  "+Set-Mark"        },
      { "APOSTROPHE", jump_mark, "+Marks"           },
      { "GRAVE",      goto_mark, "+Marks then exit" },

      -- Find
      { "f",             vim.find_char.forward,        "Find char on line"         },
      { "SHIFT + f",     vim.find_char.backward,       "Find char on line, back"   },
      { "t",             vim.find_char.till_forward,   "Till char on line"         },
      { "SHIFT + t",     vim.find_char.till_backward,  "Till char on line, back"   },
      { "n",             cc(vim.find.next_search),     "Next match"               },
      { "SHIFT + n",     cc(vim.find.prev_search),     "Prev match"               },
      { "SLASH",         cc(vim.find.search_forward),  "Search forward"           },
      { "SHIFT + SLASH", cc(vim.find.search_backward), "Search backward"          },
      { "SHIFT + 8",     cc(vim.find.forward_word),    "Search word forward (*)"  },
      { "SHIFT + 3",     cc(vim.find.backward_word),   "Search word backward (#)" },
      { "SEMICOLON",     vim.find_char.next,           "Repeat f/t (;)"           },
      { "COMMA",         vim.find_char.previous,       "Repeat f/t, reversed (,)" },

      -- Commands
      { "R",                 Submap.switch("R-CHAR"), "+Replace Char"   },
      { "SHIFT + R",         vim.replace.string,     "Replace Forward"  },
      { "SHIFT + SEMICOLON", cc(vim.command.prompt), "Command mode (:)" },

      -- Vim editor
      { LEADER .. " + N", vim.editor.open_from_submap(),                  "Edit in Vim (Normal)" },
      { LEADER .. " + I", vim.editor.open_from_submap({ insert = true }), "Edit in Vim (Insert)" },

      -- Count: 0 is special (start-of-line vs digit)
      { "0", vim.count.handle_zero, "Start of line" },

      -- Line
      { "SHIFT + MINUS", line_start, "Start of line" },
      { "SHIFT + 6",     line_start, "Start of line" },
      { "SHIFT + 4",     line_end,   "End of line"   },
      { "SHIFT + g",     last_line,  "Last line"     },
      { "SHIFT + GRAVE", tilde_last_line, "Last line" },

      -- BackSpace
      { "BackSpace", backspace_move, "Left", { repeating = true } },

      -- Insert mode
      { "i",                insert_at_cursor, "Insert before cursor"            },
      { "a",                insert_after,     "Insert after cursor"             },
      { "SHIFT + a",        insert_eol,       "Insert at end of line"           },
      { "SHIFT + i",        insert_bol,       "Insert at start of line"         },
      { "o",                open_below,       "Insert line below"               },
      { "SHIFT + o",        open_above,       "Insert line above"               },
      { "CTRL + o",         open_below_se,    "Insert line below (Shift+Enter)" },
      { "CTRL + SHIFT + o", open_above_se,    "Insert line above (Shift+Enter)" },

      -- Change / delete
      { "SHIFT + c", change_eol,    "Change to end of line"                    },
      { "SHIFT + d", delete_eol,    "Delete to end of line"                    },
      { "SHIFT + x", delete_before, "Delete char before", { repeating = true } },
      { "x",         delete_under,  "Delete char under",  { repeating = true } },

      -- Paste
      { "p",         paste, "Paste after cursor"  },
      { "SHIFT + p", paste, "Paste before cursor" },

      -- Indent
      { "SHIFT + PERIOD", indent_line,   "Indent line",   { repeating = true } },
      { "SHIFT + COMMA",  unindent_line, "Unindent line", { repeating = true } },

      -- GUI passthrough / helpers
      { "tab",         cc(Bind.pass()),          "Tab, to the app"       },
      { "SHIFT + tab", cc(Bind.pass()),          "Shift+Tab, to the app" },
      { "RETURN",      cc(Bind.pass()),          "Enter, to the app"     },
      { "q",           escape_gui,               "Escape, to the app"    },
      { "CTRL + q",    Submap.switch("NORMAL"),  "Stay in NORMAL"        },
      { "CTRL + c",    escape_gui,               "Escape, to the app"    },
      { "ALT + h",     alt_passthrough("left"),  "Alt+Left, to the app"  },
      { "ALT + j",     alt_passthrough("down"),  "Alt+Down, to the app"  },
      { "ALT + k",     alt_passthrough("up"),    "Alt+Up, to the app"    },
      { "ALT + l",     alt_passthrough("right"), "Alt+Right, to the app" },

      -- Escape (also reaches the app)
      { "ESCAPE", escape_normal, "Escape" },

      -- Global exit from vim mode
      { LEADER .. " + " .. ACT, vim.exit, "Exit HyprVim", Bind.leave_submap_opts() },
      { LEADER .. " + " .. EXIT, vim.exit, "Exit HyprVim", Bind.leave_submap_opts() },
    }
    -- stylua: ignore end
    local navigate_chord = common.navigate_chord()
    if navigate_chord then rows[#rows + 1] = { navigate_chord, common.navigate_by_hand, "Navigate mode" } end
    return rows
  end,
}).setup()
