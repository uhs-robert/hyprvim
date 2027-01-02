--- Submap lifecycle manager for HyprVim.
local Bind = require("hyprvim.lib.bind") ---@class HyprVimBindLib
local App = require("hyprvim.hypr.app") ---@class HyprVimApp
local Config = require("hyprvim.config") ---@class HyprVimConfigModule

--- @class HyprVimSubmap
local Submap = {
  --- @type table<string, SubmapSpec>
  registry = {},
  --- @type string
  current = "reset",
  --- @type string|nil
  previous = nil,
  --- Whether the focus started the last session, not the user. Only the user's shortcuts clear it: it outlives the
  --- session, so that a timer or prompt left over from it can't turn a mode on in an app that starts none.
  --- @type boolean
  started_by_focus = false,
  --- What ties the active mode to a text field in a NAVIGATE session. "focused": the mode works on that field, so losing
  --- the field brings NAVIGATE back. "awaited": a key that should open a field started INSERT, and the first field to get
  --- the focus makes it "focused". nil: no tie, as for an INSERT entered by hand.
  --- @type "awaited"|"focused"|nil
  field_claim = nil,
  --- Whether the focus went to an app where that field cannot end INSERT, and has not been back.
  --- @type boolean
  is_away_from_field = false,
  --- Address of the window in which a text field has the focus; nil when none has it or that is unknown. A change of
  --- window shows here before the field's own report, which is about 60 ms late.
  --- @type string|nil
  field_window = nil,
  --- Whether `field_window` comes from a report. After the end of a helper it is only a guess until the next one reports.
  --- @type boolean
  is_field_known = false,
}

--- Whether a text field of the focused window has the focus. Always false without `auto_insert`.
--- @return boolean
function Submap.is_in_field()
  local win = hl.get_active_window()
  return win ~= nil and Submap.field_window == win.address
end

--- Whether that field belongs to an app of files, where the keys of NORMAL would act on every file outside it.
--- @return boolean
function Submap.is_in_explorer_field() return App.is_navigate() and Submap.is_in_field() end

--- Whether an edit may be sent now. Edits go out on timers, and by then the focus can have moved from the field to the
--- files. Without `auto_insert` no field is known, so nothing is held back.
--- @return boolean
function Submap.may_edit() return not Config.auto_insert or not App.is_navigate() or Submap.is_in_field() end

--- @class SubmapContext
--- @field current  string
--- @field previous string|nil
--- @field submaps  table
--- @field is_cancelled? boolean  for on_enter: a menu was left without running any of its keys
--- @field [string] any

--- @class SubmapSpec
--- @field name      string
--- @field kind?     "text"|"navigate"|"insert"|"picker"  What the mode acts on; defaults to "text". Pickers (marks, registers) act on no app, so every app allows them
--- @field on_other_window? string  Mode to enter when another window gets the focus, for a mode tied to one window
--- @field desc?     string
--- @field enter?    string|string[]
--- @field escape?   "reset"|"previous"|string|false|fun(ctx: SubmapContext): table|nil  Exit on ESCAPE; defaults to "reset"
--- @field back?     "escape"|"previous"|string|false|fun(ctx: SubmapContext)  BackSpace target; default mirrors escape; "previous" = history via Submap.back(); false = no bind
--- @field catchall? "stay"|"cancel"|"reset"|false|fun(ctx: SubmapContext)   Unbound-key policy; defaults to false. "cancel" is for a menu that waits for a key: an unknown one does what ESCAPE does
--- @field on_enter? fun(ctx: SubmapContext)
--- @field on_exit?  fun(ctx: SubmapContext)
--- @field binds?    table[]|fun(): table[]
--- @field delay_ms? integer  Per-submap which-key HUD delay override; overrides global which_key.delay_ms
--- @field operator? boolean  Operator-pending mode; which-key HUD waits vim_delay_ms and chains delays
--- @field sticky?   boolean  Persistent mode; which-key HUD never auto-shows

--- @class SubmapHandle
--- @field enter fun()
--- @field back  fun()
--- @field setup fun()

--- Whether a menu is being left without running any of its keys.
local is_cancelling = false

--- Build a context table, optionally merged with extra fields.
--- @param extra table|nil
--- @return SubmapContext
local function context(extra)
  local ctx = { current = Submap.current, previous = Submap.previous, submaps = Submap }
  for k, v in pairs(extra or {}) do
    ctx[k] = v
  end
  return ctx
end

--- Fire the on_exit hook for a spec if present.
--- @param spec SubmapSpec|nil
--- @param from string
--- @param to   string
local function fire_exit(spec, from, to)
  if spec and spec.on_exit then spec.on_exit(context({ from = from, to = to })) end
end

--- @param name string|nil
--- @return "text"|"navigate"|"insert"|"picker"|nil  nil when the submap is not HyprVim's
function Submap.kind(name)
  local spec = Submap.registry[name]
  return spec and (spec.kind or "text")
end

--- App mode the active mode was last fitted to. It tells a NAVIGATE that came from an explorer, which follows the
--- focus back to NORMAL, from one entered by hand, which stays.
--- @type "normal"|"navigate"|nil
local fitted_to = nil

---Whether a layer (launcher, popup) has the keyboard. No mode is live then, but the tracked one still follows timers and
---the focus.
local is_held = false

---Mode that goes live once the layer gives the keyboard back.
---@type string|nil
local waiting = nil

---Make a submap live in Hyprland, or let it wait while a layer has the keyboard.
---@param name string
local function go_live(name)
  if is_held then
    waiting = name ~= "reset" and name or nil
    return
  end
  hl.dispatch(hl.dsp.submap(name))
end

---Give every key to the layer that has the keyboard. Not an exit: no hooks run, and counts, marks and selections stay.
---The user's own submaps stay live.
function Submap.hold()
  if is_held then return end
  is_held = true
  local live = hl.get_current_submap()
  if not Submap.registry[live] then return end
  waiting = live
  hl.dispatch(hl.dsp.submap("reset"))
end

---Bring the waiting mode back.
function Submap.release()
  if not is_held then return end
  local name = waiting
  is_held, waiting = false, nil
  local live = hl.get_current_submap()
  local is_in_user_submap = live ~= "" and live ~= "reset"
  if name and not is_in_user_submap then hl.dispatch(hl.dsp.submap(name)) end
end

---@return boolean
function Submap.is_held() return is_held end

---Whether a mode comes back once the layer gives the keyboard back.
---@return boolean
function Submap.is_waiting() return waiting ~= nil end

---The live submap, or the mode waiting to be.
---@return string
function Submap.active() return waiting or hl.get_current_submap() end

---Whether a prompt has the keys and brings the tracked mode back when it is done.
local is_suspended = false

---@return boolean
function Submap.is_suspended() return is_suspended end

---Whether no mode is on, waiting or suspended, and no submap of the user's own is live.
---@return boolean
function Submap.is_idle()
  local active = Submap.active()
  return (active == "" or active == "reset") and not is_suspended
end

---Whether the tracked picker, or the one that led to it, was opened with no mode on. It then belongs to no session.
local is_lone_picker = false

---@param name string
local function track(name)
  is_lone_picker = Submap.kind(name) == "picker" and (Submap.current == "reset" or is_lone_picker)
  Submap.previous = Submap.current
  Submap.current = name
  Submap.is_away_from_field = false
  -- NORMAL and every mode it leads to keep the tie, so that the loss of the field ends each of them.
  local kind = Submap.kind(name)
  if Submap.field_claim ~= "focused" or not kind or kind == "navigate" then Submap.field_claim = nil end
end

---Whether a mode that the focus started has no place in the app.
---@param app HyprVimAppPolicy|nil
---@return boolean
local function is_refused(app)
  if not Submap.started_by_focus then return false end
  -- An exclusive layer can take the focus from every window. The one that gets it afterwards decides.
  if not app then return not is_held end
  return app.start ~= "focus"
end

---Whether the active mode has to end because the focus started it and has moved on.
---@return boolean
function Submap.is_out_of_place() return not is_lone_picker and is_refused(App.focused()) end

--- The mode that suits the focused app in place of the named one.
--- @param name string  a registered submap
--- @return string|nil  nil when the app refuses the mode
local function fit(name)
  local kind = Submap.kind(name)
  local app = App.focused()
  if kind == "picker" then return name end
  if is_refused(app) then return nil end
  if not app then return name end
  if app.use == "off" then return nil end
  if app.mode == "navigate" and kind == "text" and not Submap.is_in_field() then
    -- After the end of a helper the field may still have the focus, and NAVIGATE's keys would edit it.
    local is_field_unsure = Submap.field_claim == "focused" and not Submap.is_field_known
    return is_field_unsure and "INSERT" or "NAVIGATE"
  end
  if app.mode == "normal" and kind == "navigate" and fitted_to == "navigate" then return "NORMAL" end
  return name
end

--- Whether NAVIGATE is what follows INSERT in the focused app. In a text app it can be NORMAL.
--- @return boolean
function Submap.returns_to_navigate() return fit("NAVIGATE") == "NAVIGATE" end

--- Record the focused app as the one the named mode suits. INSERT and the pickers leave the record alone, so it still
--- describes the mode they return to.
--- @param name string
local function remember_fit(name)
  local kind, app = Submap.kind(name), App.focused()
  if not app or (kind ~= "text" and kind ~= "navigate") then return end
  if kind == "text" and app.mode == "navigate" and Submap.is_in_field() then
    -- Also when the mode was on already, as after a prompt opened in another app.
    Submap.field_claim = "focused"
  elseif kind == "text" and app.mode == "normal" and fitted_to == "navigate" then
    -- NORMAL came from an explorer's field and is at home here. The late loss of that field must not end it.
    Submap.field_claim = nil
  end
  fitted_to = app.mode
end

--- Activate a named submap, or the one that suits the focused app, firing exit/enter hooks.
--- An app set to `off` refuses every mode but the pickers, which ends vim mode. So does an app that starts no mode on
--- focus, after a session that the focus started.
--- Re-entering the current submap only re-dispatches (no hooks, no state change).
--- @param name string
--- @param opts? { by_hand?: boolean, for_field?: "awaited"|"focused" }  by_hand: NAVIGATE asked for outright, so it stays in an app that suits NORMAL; for_field: see `Submap.field_claim`
function Submap.enter(name, opts)
  if name == "reset" then return Submap.reset() end
  if not Submap.registry[name] then return end

  if opts and opts.by_hand then fitted_to = nil end
  local fitting = fit(name)
  if not fitting then
    local in_user_submap = Submap.current ~= "reset" and not Submap.registry[Submap.current]
    if not in_user_submap then require("hyprvim.vim.focus").leave_vim() end
    return
  end
  name = fitting
  is_suspended = false
  remember_fit(name)
  local next_spec = Submap.registry[name]

  if name == Submap.current then
    go_live(name)
    return
  end

  local prev_name = Submap.current
  fire_exit(Submap.registry[prev_name], prev_name, name)

  track(name)
  if opts and opts.for_field then Submap.field_claim = opts.for_field end

  go_live(name)

  if next_spec.on_enter then
    next_spec.on_enter(context({ from = prev_name, to = name, spec = next_spec, is_cancelled = is_cancelling }))
  end
end

--- Return to the global (reset) submap, firing the current submap's exit hook.
---@param opts? { is_temporary?: boolean }  if is_temporary, only dispatch to Hyprland without updating state
function Submap.reset(opts)
  if opts and opts.is_temporary then
    is_suspended = Submap.registry[Submap.current] ~= nil
    go_live("reset")
    return
  end
  local prev_name = Submap.current
  fire_exit(Submap.registry[prev_name], prev_name, "reset")

  track("reset")
  fitted_to = nil
  is_suspended = false

  go_live("reset")
end

--- Exit the submap according to its spec.escape policy.
--- @param spec SubmapSpec
--- @return table|nil  bind result, e.g. to let the app have the key
function Submap.exit(spec)
  local escape = spec.escape
  if escape == nil then escape = "reset" end

  if escape == false then return end
  if escape == "reset" then return Submap.reset() end
  if escape == "previous" then return Submap.back() end
  if type(escape) == "string" then return Submap.enter(escape) end
  if type(escape) == "function" then return escape(context({ spec = spec })) end
  return Submap.reset()
end

--- Leave a menu through `leave`, which runs none of its keys.
--- @param leave fun(): table|nil
--- @return table|nil
local function without_command(leave)
  is_cancelling = true
  local is_ok, result = pcall(leave)
  is_cancelling = false
  if not is_ok then error(result, 0) end
  return result
end

--- Drop the count and register of a command that has just been cancelled. In a menu a command is still being typed, or
--- as in F-CHAR it can be running.
local function drop_unless_in_menu()
  local spec = Submap.registry[Submap.current]
  if spec and spec.catchall == "cancel" then return end
  require("hyprvim.vim.lib.count").clear()
  require("hyprvim.vim.features.registers").cancel_pending()
end

--- Cancel the command that a menu belongs to, as vim does: its count and register go too.
--- @param spec SubmapSpec
--- @return table|nil
local function cancel(spec)
  local result = without_command(function() return Submap.exit(spec) end)
  drop_unless_in_menu()
  return result
end

--- Return a function that switches to a named submap.
--- @param name string
--- @return fun()
function Submap.switch(name)
  return function() Submap.enter(name) end
end

--- Go back to the previous submap, or reset if there is none.
function Submap.back()
  local prev = Submap.previous
  if prev and prev ~= "reset" then
    Submap.enter(prev)
    Submap.previous = nil
    return
  end
  return Submap.reset()
end

--- Swap the active mode for the one that suits the focused app, if it is another one.
function Submap.refit()
  local active = Submap.active()
  if not Submap.registry[active] then return end
  if fit(active) == active then return remember_fit(active) end
  Submap.enter(active)
end

--- Reconcile tracked state with a keybinds.submap event (covers raw/async dispatches, such as the editor's return).
--- State only: hooks fire only when the focused app needs another mode.
--- @param name string|nil  event payload ("" = reset)
function Submap.sync(name)
  if name == nil or name == "" or name == "reset" then
    -- The user's own submaps end without `Submap.reset`. One of HyprVim's stays tracked: a prompt or layer brings it back.
    if not Submap.registry[Submap.current] then Submap.current = "reset" end
    return
  end
  local is_stale = name ~= hl.get_current_submap()
  if is_stale then return end
  is_suspended = false
  local is_tracked = name == Submap.current
  if not is_tracked then track(name) end
  if is_held and Submap.registry[name] then
    waiting = name
    hl.dispatch(hl.dsp.submap("reset"))
  end
  -- A closing layer brings the tracked mode back just before a window has the focus again.
  if is_tracked and not App.focused() then return end
  -- Also for the tracked mode: after a raw reset it is still tracked, and the focus can have moved to another app.
  Submap.refit()
end

--- Resolve catchall policy, defaulting to false.
--- @param spec SubmapSpec
local function normalize_catchall(spec)
  if spec.catchall == nil then return false end
  return spec.catchall
end

--- Evaluate binds, calling the function if it is one.
--- @param binds table[]|fun(): table[]|nil
--- @return table[]|nil
local function resolve_binds(binds)
  if type(binds) == "function" then return binds() end
  return binds
end

--- Merge user keymap overrides for a named submap on top of built-in binds.
--- User entries with a matching key replace the built-in entry, in a menu however they spell it; new keys are appended.
--- @param name         string
--- @param builtin      table[]|nil
--- @param is_menu      boolean
--- @return table[]
local function merge_user_keymaps(name, builtin, is_menu)
  local cfg = require("hyprvim.config") --[[@as HyprVimConfig]]
  local user = cfg.keymaps and cfg.keymaps[name]
  if not user or #user == 0 then return builtin or {} end

  local overridden = {}
  for _, row in ipairs(user) do
    local keys = type(row[1]) == "table" and row[1] or { row[1] }
    for _, k in ipairs(keys) do
      overridden[k] = true
    end
  end
  local is_bound_by_user = Bind.chords_of(user)

  local result = {}
  for _, row in ipairs(builtin or {}) do
    local keys = type(row[1]) == "table" and row[1] or { row[1] }
    local skip = false
    for _, k in ipairs(keys) do
      if overridden[k] or is_menu and is_bound_by_user(k) then
        skip = true
        break
      end
    end
    if not skip then result[#result + 1] = row end
  end

  for _, row in ipairs(user) do
    -- shift opts from [3] to [4] so Bind.keys treats it correctly
    result[#result + 1] = type(row[3]) == "table" and { row[1], row[2], nil, row[3] } or row
  end
  return result
end

--- Invoke an action: calls if function, dispatches if HL dispatcher.
--- @param action HL.Dispatcher|function
local function run(action)
  if type(action) == "function" then return action() end
  return hl.dispatch(action)
end

--- Wrap rows with opts.oneshot = true so their action calls exit_fn after firing.
--- Marks wrapped rows opts.keep = true to prevent double-wrap.
--- @param rows    table[]
--- @param exit_fn fun()
--- @return table[]
local function apply_individual_oneshots(rows, exit_fn)
  local result = {}
  for _, row in ipairs(rows) do
    local opts = row[4]
    if type(opts) == "table" and opts.oneshot then
      local kept = { keep = true }
      for k, v in pairs(opts) do
        if k ~= "oneshot" then kept[k] = v end
      end
      result[#result + 1] = {
        row[1],
        function()
          run(row[2])
          exit_fn()
        end,
        row[3],
        kept,
      }
    else
      result[#result + 1] = row
    end
  end
  return result
end

--- Wrap all rows so every action calls exit_fn after firing (oneshot mode).
--- Skips rows already marked opts.keep = true.
--- @param rows    table[]
--- @param exit_fn fun()
--- @return table[]
local function wrap_oneshot(rows, exit_fn)
  local wrapped = {}
  for _, row in ipairs(rows) do
    local opts = row[4]
    if type(opts) == "table" and opts.keep then
      wrapped[#wrapped + 1] = row
    else
      wrapped[#wrapped + 1] = {
        row[1],
        function()
          run(row[2])
          exit_fn()
        end,
        row[3],
        opts,
      }
    end
  end
  return wrapped
end

--- Bind every key that the rows of a menu leave free to `on_unknown`. Not done with a catchall function: Hyprland runs a
--- catchall for a Shift on its way to `G`, a click and the wheel as well. Without a description the binds stay out of the
--- which-key HUD and the key list.
--- @param rows       table[]
--- @param on_unknown fun()
local function add_unknown_keys(rows, on_unknown)
  for _, chord in ipairs(Bind.free_answer_chords(rows)) do
    rows[#rows + 1] = { chord, on_unknown }
  end
end

--- Mouse buttons (left, right, middle, side, extra, forward, back, task) and wheel directions, in Hyprland's bind
--- names.
local mouse_inputs = {
  "mouse:272",
  "mouse:273",
  "mouse:274",
  "mouse:275",
  "mouse:276",
  "mouse:277",
  "mouse:278",
  "mouse:279",
  "mouse_up",
  "mouse_down",
  "mouse_left",
  "mouse_right",
}

--- Register the catchall bind for a submap.
--- @param catchall "stay"|"cancel"|"reset"|false|fun(ctx: SubmapContext)
--- @param exit_fn  fun()
--- @param spec     SubmapSpec
local function bind_catchall(catchall, exit_fn, spec)
  local opts = { release = true, ignore_mods = true }
  if catchall == "stay" or catchall == "cancel" then
    -- Hyprland 0.57 also runs a catchall on mouse button and wheel events, so this catchall swallowed every click and
    -- scroll. A bind that matches stops the catchall, and non_consuming hands the event on to the window.
    for _, input in ipairs(mouse_inputs) do
      hl.bind(input, hl.dsp.no_op(), { ignore_mods = true, non_consuming = true, transparent = true })
    end
    hl.bind("catchall", hl.dsp.no_op(), opts)
  elseif catchall == "reset" then
    hl.bind("catchall", exit_fn, opts)
  elseif type(catchall) == "function" then
    hl.bind("catchall", function() catchall(context({ spec = spec })) end, opts)
  end
end

--- Declare a submap and return a handle with enter/exit/back/setup methods.
--- Call handle.setup() once during startup to register all binds.
--- @param spec SubmapSpec
--- @return SubmapHandle
function Submap.define(spec)
  Submap.registry[spec.name] = spec

  local M = {}

  function M.enter() Submap.enter(spec.name) end

  local is_menu = spec.catchall == "cancel"
  local function exit() return Submap.exit(spec) end

  function M.exit()
    if is_menu then return cancel(spec) end
    return exit()
  end

  local function go_back()
    local back = spec.back
    if back == nil then return M.exit() end
    if back == false then return end
    if back == "escape" then return M.exit() end
    if back == "previous" then return Submap.back() end
    if type(back) == "string" then return Submap.enter(back) end
    if type(back) == "function" then return back(context({ spec = spec })) end
    M.exit()
  end

  function M.back()
    if not is_menu then return go_back() end
    local result = without_command(go_back)
    drop_unless_in_menu()
    return result
  end

  local function on_unknown_key()
    if not require("hyprvim.hypr").is_command_finishing() then return M.exit() end
  end

  function M.setup()
    if spec.enter then Bind.key(spec.enter, M.enter, spec.desc or ("+" .. spec.name)) end

    hl.define_submap(spec.name, function()
      local catchall = normalize_catchall(spec)
      local raw_binds =
        apply_individual_oneshots(merge_user_keymaps(spec.name, resolve_binds(spec.binds), is_menu) or {}, exit)
      local binds = catchall == "reset" and wrap_oneshot(raw_binds, M.exit) or raw_binds
      local is_bound = Bind.chords_of(binds)
      -- A key that the user's keymaps give to a menu does only what they say. In a mode ESCAPE still has to lead out.
      local function is_free(key) return not (is_menu and is_bound(key)) end

      if spec.escape ~= false then
        if is_free("ESCAPE") then binds[#binds + 1] = { "ESCAPE", M.exit, "Exit " .. spec.name } end
        if spec.back ~= false and is_free("BackSpace") then
          local back_opts = catchall == "reset" and Bind.leave_submap_opts() or nil
          local back_label = type(spec.back) == "string" and ("Back to " .. spec.back) or ("Exit " .. spec.name)
          binds[#binds + 1] = { "BackSpace", M.back, back_label, back_opts }
        end
      end

      if is_menu then add_unknown_keys(binds, on_unknown_key) end
      Bind.keys(binds)
      bind_catchall(catchall, M.exit, spec)
    end)
  end

  return M
end

return Submap
