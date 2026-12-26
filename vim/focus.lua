-- vim/focus.lua
-- Keep the active mode in step with the focused app.

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local App = require("hyprvim.hypr.app") ---@class HyprVimApp

--- @class VimFocus
local Focus = {}

---Address of the window that last got the focus; nil while no window has it, as between one closing and the next.
---@type string|nil
local focused_address = nil

---Exit vim mode for an app set to `off`, dropping whatever a half-typed command left behind.
function Focus.leave_vim()
  require("hyprvim.vim.lib.count").clear()
  require("hyprvim.vim.features.registers").clear_pending()
  require("hyprvim.vim.features.marks").clear_after()
  require("hyprvim.vim.exit")()
end

---Handler for `window.active`.
local function on_window_active()
  -- Asked for here because the event still names a closed window, whose address the next window can get.
  local win = hl.get_active_window()
  local address = win and win.address
  -- The event can repeat for the same window. A mark or register menu opened over an `off` app must survive that.
  local is_new_window = address ~= focused_address
  focused_address = address
  if not win or not is_new_window then return end

  -- Nothing to do outside vim mode, during a prompt (submap reset, state kept) and in the user's own submaps.
  local spec = Submap.registry[Submap.active()]
  if not spec then return end

  if App.is_off() then return Focus.leave_vim() end
  if spec.on_other_window then return Submap.enter(spec.on_other_window) end
  Submap.refit()
end

---Register the focus handler. Call once the submaps are defined.
---A config reload keeps the live submap but loses what this module and the submap state know about it, so a mode could
---stay on in a text app. HyprVim turns off instead, and the window that has the focus does not count as new.
function Focus.start()
  if Submap.registry[hl.get_current_submap()] then Focus.leave_vim() end
  local win = hl.get_active_window()
  focused_address = win and win.address
  hl.on("window.active", on_window_active)
end

return Focus
