-- vim/features/registers.lua
-- Vim-like register system.
--
-- Named registers: a-z
-- Special registers:
--   "  unnamed (syncs with system clipboard)
--   +  system clipboard (explicit opt-in; yank/delete write snapshot file, paste reads it. Pre-vim clipboard or latest + yank)
--   0  yank register (last register-less yank)
--   1-9 delete history (deletes of whole lines or over a line break, also into another register; newest->1)
--   -  small delete (last register-less delete within a line)
--   _  black hole (yank/delete without affecting any register)
--   /  search register (read-only, mirrors find-state.json)

local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local Clipboard = require("hyprvim.lib.clipboard") ---@class Clipboard
local Find = require("hyprvim.vim.features.find") ---@class Find
local Utils = require("hyprvim.lib.utils") ---@class HyprVimUtils
local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap

--- @class Registers
--- @field enter_registers fun()  enter the REGISTERS submap
local Registers = {}

local DEFAULT_REG = '"'

---Mode that holds the keys while an edit waits for the app or the clipboard.
Registers.WAIT_MODE = "V-WAIT"

local function state_dir() return require("hyprvim.config").state_dir .. "/registers" end
local function reg_path(name) return state_dir() .. "/" .. name end
local function pending_path() return state_dir() .. "/pending-register" end

-- Register file I/O.
local function reg_read(name) return Utils.read_head(reg_path(name)) end

local function reg_write(name, content)
  local f = io.open(reg_path(name), "w")
  if not f then return end
  f:write(content)
  f:close()
end

--- A register typed before commands that are on their way. The first of them that needs one takes it.
--- @class TypedRegister
--- @field name string

---@type TypedRegister|nil the pending one, once a command was typed behind it
local typed

---Set the pending register for the next operation (cleared after use).
---@param name string register name
function Registers.set_pending(name)
  typed = nil
  local f = io.open(pending_path(), "w")
  if f then
    f:write(name)
    f:close()
  end
end

---Return the pending register name, or `"` (unnamed) if none is set.
---@return string
function Registers.get_pending()
  local f = io.open(pending_path(), "r")
  if not f then return DEFAULT_REG end
  local s = f:read("*a"):gsub("%s+$", "")
  f:close()
  return (s ~= "" and s) or DEFAULT_REG
end

---Clear the pending register without reading it.
function Registers.clear_pending()
  typed = nil
  os.remove(pending_path())
end

---The pending register, for a command that reads it later. Clearing or setting the pending one does not change it.
---@return TypedRegister
function Registers.typed()
  typed = typed or { name = Registers.get_pending() }
  return typed
end

---@param command HyprVimPendingCommand
---@return string
local function take_register(command)
  local register = command.register
  local name = register.name
  register.name = DEFAULT_REG
  if register == typed then Registers.clear_pending() end
  return name
end

---Save content to a register. No-op for the read-only `/` register.
---@param name string register name
---@param content string
function Registers.save(name, content)
  if name == "/" then return end -- read-only
  reg_write(name, content)
end

---Read a register.
---@param name string register name (e.g. `"a"`, `"*"`)
---@param cb fun(content: string)  at once, except for `*`
function Registers.read(name, cb)
  if name == "/" then return cb(Find.get_term()) end
  if name == "+" then return cb(Utils.read_head(Clipboard.pre_vim_path())) end
  if name == "*" then return Clipboard.read_primary_async(150, cb) end
  cb(reg_read(name))
end

---Load a register's content to the clipboard. Empty registers don't touch clipboard.
---@param name string register name (e.g. `"a"`, `"*"`)
---@param on_loaded fun(content: string) called with the register content once apps get it from the clipboard, or at
--- once with an empty string when the register is empty
function Registers.load(name, on_loaded)
  Registers.read(name, function(content)
    if content == "" then return on_loaded("") end
    Clipboard.write(content, nil, function() on_loaded(content) end)
  end)
end

-- Cycle numbered registers 1->9 (oldest drops off, newest->1).
local function cycle_numbered()
  for i = 8, 1, -1 do
    local src = reg_path(tostring(i))
    local dst = reg_path(tostring(i + 1))
    local f = io.open(src, "r")
    if f then
      local content = f:read("*a")
      f:close()
      reg_write(tostring(i + 1), content)
      os.remove(src)
    else
      os.remove(dst)
    end
  end
end

-- Push content onto the numbered 1-9 ring; skips empty and consecutive-duplicate content.
---@param content string
---@param reg string  the register of the delete, which holds the content already: as in vim, `"1dd` also ends up in 2
local function push_numbered(content, reg)
  local is_repeat = reg ~= "1" and content == reg_read("1")
  if content == "" or is_repeat then return end
  cycle_numbered()
  reg_write("1", content)
end

--- A cut or copy that still has clipboard work ahead: reading its text into the registers, or putting the old clipboard
--- back. `Registers.hold_clipboard` makes one with only the first two fields and `settle`.
--- @class UnsettledEdit
--- @field command   HyprVimPendingCommand
--- @field registers table<string, boolean>  the ones that will hold its text
--- @field is_chars? boolean  an `x` or `X` without a register
--- @field fills_history? boolean  a delete: `-` and 1-9 can change, and only its text tells which
--- @field settle    fun(cb: fun())  do the work as soon as the app allows it, then call `cb`
--- @field abandon   fun()  leave the work undone, unless something waits for it
--- @field is_abandoned? boolean  a read that runs already must not save its text

---@type UnsettledEdit|nil the latest one
local unsettled

-- The app needs a moment to put a cut or copy on the clipboard. The long waits are for a slow app and end early when
-- something else needs the clipboard.
local MIN_SETTLE_MS, YANK_SETTLE_MS, CUT_SETTLE_MS = 30, 150, 200
local WRITE_SETTLE_MS = 50

-- An app takes the text off the clipboard a moment after the paste key, a slow one this long.
local PASTE_HOLD_MS = 200

--- @class PasteHold
--- @field waiters     (fun())[]
--- @field restore?    fun(done: fun())  puts the old clipboard back once the app has the text; nil once a newer cut or copy owns the clipboard
--- @field is_restoring boolean
--- @field is_session_over boolean  what the next session does has to come after the restore of the clipboard

---@type PasteHold|nil set while the app may still have to take the text of a paste over a selection
local paste_hold

---Keep the text on the clipboard until the app has had time to take it. Call it with the paste key.
---@param restore? fun(done: fun())  puts the old clipboard back after that
function Registers.hold_paste(restore)
  local hold = { waiters = {}, is_session_over = false, is_restoring = false, restore = restore }
  paste_hold = hold
  local function release()
    if paste_hold == hold then paste_hold = nil end
    for _, waiter in ipairs(hold.waiters) do
      waiter()
    end
  end
  local function finish()
    if not hold.restore then return release() end
    -- It is about to cut or copy, which the restore would overwrite.
    if Hypr.is_burst_under_way() then return hl.timer(finish, { timeout = MIN_SETTLE_MS, type = "oneshot" }) end
    hold.is_restoring = true
    hold.restore(release)
  end
  hl.timer(finish, { timeout = PASTE_HOLD_MS, type = "oneshot" })
end

---Leave the clipboard to a newer cut or copy.
local function drop_restore()
  if paste_hold then paste_hold.restore = nil end
end

---@param command HyprVimPendingCommand
---@param registers table<string, boolean>
---@param settle_ms integer
---@param work fun(done: fun(), edit: UnsettledEdit)
local function settle_later(command, registers, settle_ms, work)
  local waiters = {}
  local is_long = command.extra_read_ms > 0
  local is_ready, is_started = false, false
  local edit = { command = command, registers = registers }

  local function start()
    if is_started then return end
    is_started = true
    work(function()
      if unsettled == edit then unsettled = nil end
      for _, waiter in ipairs(waiters) do
        waiter()
      end
    end, edit)
  end

  function edit.settle(cb)
    waiters[#waiters + 1] = cb
    if is_ready and not is_long then start() end
  end

  function edit.abandon()
    if #waiters > 0 then return end
    is_started = true
    edit.is_abandoned = true
    unsettled = nil
  end

  unsettled = edit
  drop_restore()
  hl.timer(function()
    is_ready = true
    if #waiters > 0 and not is_long then start() end
  end, { timeout = MIN_SETTLE_MS, type = "oneshot" })
  hl.timer(start, { timeout = settle_ms + command.extra_read_ms, type = "oneshot" })
end

---Whether `cb` has to wait for the app to take the pasted text. Most commands send keys, which the app takes in order,
---and a wait would let the motion typed next go first. The restore of the user's clipboard and `r` write to it themselves.
---@param hold PasteHold
---@param cb? fun()
---@return boolean
local function must_follow_paste(hold, cb)
  if cb == Clipboard.restore_pre_vim then hold.is_session_over = true end
  -- A command with `"_` saves the clipboard first, and would take the pasted text for the user's.
  local needs_old_clipboard = hold.restore and Registers.get_pending() == "_"
  return hold.is_session_over or hold.is_restoring or needs_old_clipboard or Submap.is_suspended()
end

---Whether a command that cuts or copies now would wait for a paste before it.
---@return boolean
function Registers.must_wait_for_paste() return paste_hold ~= nil and must_follow_paste(paste_hold) end

---Finish the clipboard work of the last cut or copy, and the save of the user's clipboard, then call `cb`. Needed before
---anything else changes the clipboard. Callbacks run in the order they came, which keeps the restore of a session that
---ends ahead of the save of the next one.
---A long selection is not waited for: that can take seconds, and an early read would get older text.
---@param cb fun()
---@param is_text_needed? boolean  wait for a long selection as well
function Registers.settle(cb, is_text_needed)
  if paste_hold and must_follow_paste(paste_hold, cb) then
    paste_hold.waiters[#paste_hold.waiters + 1] = function() Registers.settle(cb, is_text_needed) end
    return
  end
  local is_long = unsettled and unsettled.command.extra_read_ms > 0
  if not unsettled or is_long and not is_text_needed then return Clipboard.after_save(cb) end
  unsettled.settle(function() Clipboard.after_save(cb) end)
end

---As `settle` with the text needed, and wait also for the app to take a pasted text. For work that writes to the clipboard.
---@param cb fun()
function Registers.settle_for_write(cb)
  Registers.settle(function()
    if not paste_hold then return cb() end
    -- By the end of the wait there can be another cut.
    paste_hold.waiters[#paste_hold.waiters + 1] = function() Registers.settle_for_write(cb) end
  end, true)
end

---Let `settle` wait for work that uses the clipboard for a while. Call it when nothing is left to settle.
---@return fun() release  has to be called when the work is done
function Registers.hold_clipboard()
  local waiters = {}
  local work = {
    command = { extra_read_ms = 0 },
    registers = {},
    settle = function(cb) waiters[#waiters + 1] = cb end,
  }
  unsettled = work
  return function()
    if unsettled == work then unsettled = nil end
    for _, waiter in ipairs(waiters) do
      waiter()
    end
  end
end

---Let an `x` that follows another one at once go ahead, or a motion typed next would act before it. The text of the first
---is then in no register, as in vim, where `-` and the unnamed register hold only the last `x`. An `x` with a register of
---its own waits: the unnamed register can still need that text, as after `"_x`.
function Registers.skip_chars()
  if unsettled and unsettled.is_chars and Registers.get_pending() == DEFAULT_REG then unsettled.abandon() end
end

---Save text to `reg`, the unnamed register and the history.
---@param reg string
---@param content string
---@param save_history fun(content: string, reg: string)
local function save_to_registers(reg, content, save_history)
  if reg == "*" then
    Clipboard.write_primary(content)
  else
    reg_write(reg, content)
  end
  if reg ~= DEFAULT_REG then reg_write(DEFAULT_REG, content) end
  save_history(content, reg)
  if reg == "+" then
    -- Persist to pre-vim file so content survives vim exit via restore_pre_vim.
    local f = io.open(Clipboard.pre_vim_path(), "w")
    if f then
      f:write(content)
      f:close()
    end
  end
end

---@param content string
---@param reg string
local function save_yank_history(content, reg)
  if reg == DEFAULT_REG then reg_write("0", content) end
end

--- @class DeleteKind
--- @field linewise? boolean  the command deletes whole lines. The text does not tell: `dd` cuts a line without its break.

---@param kind DeleteKind
---@return fun(content: string, reg: string)
local function delete_history(kind)
  return function(content, reg)
    if kind.linewise or content:find("\n", 1, true) then
      push_numbered(content, reg)
    elseif reg == DEFAULT_REG then
      reg_write("-", content)
    end
  end
end

---Save text that a paste has replaced. As in vim, a register typed with the paste is only where its text came from.
---@param content string
---@param kind DeleteKind
function Registers.save_replaced(content, kind) save_to_registers(DEFAULT_REG, content, delete_history(kind)) end

---Save what the app just cut or copied, see `save_to_registers`.
---@param command HyprVimPendingCommand
---@param reg string
---@param settle_ms integer
---@param history string|nil  the history register that will hold the text, nil while that depends on the text
---@param save_history fun(content: string, reg: string)
local function save_later(command, reg, settle_ms, history, save_history)
  local registers = { [reg] = reg ~= "/", [DEFAULT_REG] = true }
  if history then registers[history] = true end

  settle_later(command, registers, settle_ms, function(done, edit)
    Clipboard.read_async(1, function(content)
      if content == "" or edit.is_abandoned then return done() end
      save_to_registers(reg, content, save_history)
      done()
    end)
  end)
end

---Black hole: run `edit`, then put the clipboard back as it was.
---@param command HyprVimPendingCommand
---@param edit fun(): boolean  false when nothing was sent
local function edit_without_register(command, edit)
  Clipboard.read_async(1, function(backup)
    if not command.is_in_window() then return command.drop() end
    if not edit() then return end
    settle_later(command, {}, CUT_SETTLE_MS, function(done)
      Clipboard.write(backup)
      hl.timer(done, { timeout = WRITE_SETTLE_MS, type = "oneshot" })
    end)
  end)
end

---Whether an `I` or `A` typed right behind the command has let go of the selection and entered INSERT. Copying or cutting
---then takes the line in some editors, and would save the old clipboard in the others.
---@return boolean
function Registers.is_selection_released() return Submap.kind(Submap.current) == "insert" end

---Handle yank: send the copy shortcut, then async-save the clipboard to the pending
---register. Vim semantics: unnamed always fills, `0` only on a register-less yank.
---@param mods string modifiers for the copy shortcut (e.g. `"CTRL"`)
---@param key string key for the copy shortcut (e.g. `"c"`)
---@param opts? { return_mode?: string, collapse?: boolean|Shortcut[] } `return_mode`: submap to
--- switch to with the copy (default `"NORMAL"`); `collapse`: send LEFT, or these keys, after the
--- copy to collapse the selection (vim moves the cursor to the start of the yanked text)
---@param command? HyprVimPendingCommand from `send_burst`, when it made the selection
---@param was_selected? boolean the selection was there before the command, so `I` or `A` can have let go of it
function Registers.handle_yank(mods, key, opts, command, was_selected)
  if not command then
    return Hypr.send_burst({}, function(started) Registers.handle_yank(mods, key, opts, started, true) end)
  end
  opts = opts or {}
  local reg = take_register(command)
  require("hyprvim.whichkey").cancel_pending()

  local function copy()
    if was_selected and Registers.is_selection_released() then return false end
    Hypr.send(mods, key)
    local collapse = opts.collapse == true and { { "", "LEFT" } } or opts.collapse
    if collapse then Hypr.send_all(collapse) end
    command.finish(opts.return_mode or "NORMAL")
    return true
  end

  if reg == "_" then return edit_without_register(command, copy) end
  if not copy() then return end
  save_later(command, reg, YANK_SETTLE_MS, reg == DEFAULT_REG and "0" or nil, save_yank_history)
end

---Yank a motion that covers no text: as in vim, that empties the registers a yank would fill.
function Registers.yank_nothing()
  local reg = Registers.get_pending()
  Registers.clear_pending()
  if reg == "_" then return end
  Registers.settle(function() save_to_registers(reg, "", save_yank_history) end)
end

---Handle delete: send Ctrl+X, then async-save the clipboard to the pending register.
---Vim semantics: unnamed always fills. Whole lines and text with a line break also cycle the
---numbered history (1-9), whatever the register; a smaller register-less delete goes to `-`.
---@param return_mode? string submap to switch to with the cut (default `"NORMAL"`)
---@param command? HyprVimPendingCommand from `send_burst`, when it made the selection
---@param is_chars? boolean for `x` and `X`, see `Registers.skip_chars`
---@param kind? DeleteKind
---@param was_selected? boolean the selection was there before the command, so `I` or `A` can have let go of it
function Registers.handle_delete(return_mode, command, is_chars, kind, was_selected)
  if not command then
    return Hypr.send_burst(
      {},
      function(started) Registers.handle_delete(return_mode, started, is_chars, kind, true) end
    )
  end
  kind = kind or {}
  local reg = take_register(command)
  require("hyprvim.whichkey").cancel_pending()

  local function cut()
    if not Submap.may_edit() then return false end
    if was_selected and Registers.is_selection_released() then return false end
    Hypr.send("CTRL", "x")
    command.finish(return_mode or "NORMAL")
    return true
  end

  if reg == "_" then return edit_without_register(command, cut) end
  if not cut() then return end
  save_later(command, reg, CUT_SETTLE_MS, kind.linewise and "1" or nil, delete_history(kind))
  unsettled.is_chars = is_chars and reg == DEFAULT_REG
  unsettled.fills_history = true
  -- The history moves on after the text is saved there, so `"2dd` leaves the older text of 1 in 2.
  if reg:find("^[2-9]$") then unsettled.registers[reg] = nil end
end

---Handle paste: load the pending register to the clipboard, then send the paste shortcut.
---@param mods string modifiers for the paste shortcut (e.g. `"CTRL"`)
---@param key string key for the paste shortcut (e.g. `"v"`)
---@param return_mode? string submap to switch to after pasting (default `"NORMAL"`)
---@param count? integer how many times to send the paste shortcut (default 1)
---@param is_over_selection? boolean as in vim, an empty register then deletes the selection
function Registers.handle_paste(mods, key, return_mode, count, is_over_selection)
  return_mode = return_mode or "NORMAL"
  local command = Hypr.begin_command()
  count = (count and count > 0) and count or 1
  local reg = Registers.get_pending()
  Registers.clear_pending()

  local shortcuts = {}
  for _ = 1, count do
    shortcuts[#shortcuts + 1] = { mods, key }
  end

  -- The app handles its keys in order, so its clipboard holds this text by the time it sees the paste. Loading the
  -- register would paste older text and hide the new one from the read.
  if unsettled and unsettled.registers[reg] and unsettled.command.is_in_window() then
    if not Submap.may_edit() then return end
    Hypr.send_burst(shortcuts)
    return command.finish(return_mode)
  end

  local edit ---@type SelectionEdit|nil
  if paste_hold then
    -- A motion typed during the longer wait would go first.
    edit = require("hyprvim.vim.features.visual").begin_edit(is_over_selection == true)
    command = Hypr.begin_command()
  end
  local mode = Submap.current

  local is_text_needed = unsettled ~= nil and unsettled.fills_history and reg:find("^[-1-9]$") ~= nil
  local function give_up()
    if edit then return edit.give_up() end
    command.drop()
  end

  ---@param keys Shortcut[]
  local function send_and_finish(keys)
    -- Escape or another window can have come while the register was loaded.
    local is_still_wanted = not is_over_selection or (command.is_in_window() and Submap.current == mode)
    if edit then is_still_wanted = edit.may_go_on() end
    if not is_still_wanted or not Submap.may_edit() then return give_up() end
    -- The keys take the selection away, so the end of the mode need not.
    if edit then edit.has_selection = false end
    Hypr.send_all(keys)
    command.finish(return_mode)
  end

  local function load_and_paste()
    if edit and not edit.may_go_on() then return give_up() end
    -- The wait for a long selection leaves time to go to another window.
    if is_text_needed and not command.is_in_window() then return command.drop() end
    Registers.load(reg, function(content)
      if content ~= "" then return send_and_finish(shortcuts) end
      if not is_over_selection then return command.finish(return_mode) end
      -- This can still be the bind handler, which Hyprland runs again on key-up when it sends keys itself.
      Hypr.send_burst({}, function() send_and_finish({ { "", "Delete" } }) end)
    end)
  end
  if edit then return Registers.settle_for_write(load_and_paste) end
  Registers.settle(load_and_paste, is_text_needed)
end

return Registers
