-- vim/focus.lua
-- Keep the active mode in step with the focused app, and start one in an app set to `start = "focus"`.

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local App = require("hyprvim.hypr.app") ---@class HyprVimApp
local Field = require("hyprvim.vim.field") ---@class VimField

--- @class VimFocus
local Focus = {}

---Address of the window that last got the focus; nil while no window has it, as between one closing and the next.
---@type string|nil
local focused_address = nil

---Class of the app that last had the focus; nil once no window has it. A mode starts only when this changes, so after
---the user leaves it, it stays off in the app's dialogs and other windows until the focus has been elsewhere.
---@type string|nil
local focused_class = nil

---Class of the app that got the focus and still has to start NAVIGATE. While one of the user's own submaps is live it
---stays here until that submap ends.
---@type string|nil
local class_to_start = nil

local DEFER_MS = 1

---Forget whatever a half-typed command left behind.
function Focus.drop_command()
  require("hyprvim.vim.lib.count").clear()
  require("hyprvim.vim.features.registers").clear_pending()
  require("hyprvim.vim.features.marks").clear_after()
  require("hyprvim.vim.lib.line_motion").reset()
end

---Exit vim mode for an app that refuses it.
function Focus.leave_vim()
  Focus.drop_command()
  require("hyprvim.vim.exit")()
end

---Start NAVIGATE in the app that is due for it, unless something changed meanwhile.
---Deferred, because a mark jump from outside vim mode focuses the window first and then exits vim mode, and one
---of the user's own submaps can end right before the next one starts.
local function start_navigate_soon()
  hl.timer(function()
    local win = hl.get_active_window()
    -- The class and not the window, because a dialog of the app can take the focus before the timer runs.
    if not win or win.class ~= class_to_start then return end
    if not Submap.is_idle() then
      if Submap.registry[Submap.active()] then class_to_start = nil end
      return
    end
    class_to_start = nil
    Submap.started_by_focus = true
    Submap.enter("NAVIGATE")
    Field.check_new_window()
  end, { timeout = DEFER_MS, type = "oneshot" })
end

---When no window has the focus, forget the last app and end a mode that the focus started.
---Deferred, because behind a closing layer the window gets the focus back only after the layer's own event.
function Focus.check_for_no_window()
  hl.timer(function()
    if hl.get_active_window() or Submap.is_held() then return end
    focused_class, class_to_start = nil, nil
    if Submap.registry[Submap.active()] and Submap.is_out_of_place() then Focus.leave_vim() end
  end, { timeout = DEFER_MS, type = "oneshot" })
end

---Handler for `window.active`.
local function on_window_active()
  -- Asked for here because the event still names a closed window, whose address the next window can get.
  local win = hl.get_active_window()
  local address = win and win.address
  -- The event can repeat for the same window. A mark or register menu opened over an `off` app must survive that.
  local is_new_window = address ~= focused_address
  focused_address = address
  if not win then return Focus.check_for_no_window() end
  if not is_new_window then return end
  local is_new_app = win.class ~= focused_class
  -- HyprVim's own prompt or editor, opened after the user left the mode, is no visit to another app. With a mode on it
  -- is one, so that a mode which ends in the `:help` window comes back.
  local is_own_window = win.class:find("^hyprvim%-") ~= nil
  if not (is_own_window and Submap.is_idle()) then focused_class = win.class end

  -- Nothing to do outside vim mode, during a prompt (submap reset, state kept) and in the user's own submaps.
  local spec = Submap.registry[Submap.active()]
  if is_new_app then
    local is_due = App.starts_on_focus() and (not spec or spec.kind == "picker")
    class_to_start = is_due and win.class or nil
    if is_due then start_navigate_soon() end
  end
  if not spec then return Field.follow_window() end

  if App.is_off() or Submap.is_out_of_place() then
    Focus.leave_vim()
    return Field.follow_window()
  end
  -- Before `Field` takes its field to be in this window: that can still be the last window's, and NORMAL would stay on.
  if spec.on_other_window then
    Submap.enter(spec.on_other_window)
  else
    Submap.refit()
  end
  Field.check_new_window()
end

---Handler for `keybinds.submap`.
---@param name string|nil  "" or nil when no submap is live any more
local function on_submap(name)
  -- A mode of HyprVim's own takes the place of the start. Leaving it is a manual exit.
  if Submap.registry[name] then class_to_start = nil end
  local has_ended = name == nil or name == "" or name == "reset"
  if has_ended and class_to_start then start_navigate_soon() end
end

---Register the focus handlers. Call once the submaps are defined.
---A config reload keeps the live submap but loses what this module and the submap state know about it, so a mode could
---stay on in a text app. HyprVim turns off instead, and the window that has the focus does not count as new.
function Focus.start()
  if Submap.registry[hl.get_current_submap()] then Focus.leave_vim() end
  local win = hl.get_active_window()
  if win then
    focused_address, focused_class = win.address, win.class
  end
  hl.on("window.active", on_window_active)
  hl.on("keybinds.submap", on_submap)
end

return Focus
