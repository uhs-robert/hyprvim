-- vim/init.lua
-- Public API for the vim engine. Submaps require("hyprvim.vim") to call into this.
--
-- Usage from a submap callback:
--   local vim = require("hyprvim.vim")
--   vim.motion.send("j")          -- move down
--   vim.count.append("3")         -- accumulate count
--   vim.marks.set("a")            -- set mark a
--   vim.registers.handle_yank("CTRL", "c", { collapse = true })

-- stylua: ignore
local lib      = require("hyprvim.vim.lib") ---@class VimLib
local exit = require("hyprvim.vim.exit")
local focus = require("hyprvim.vim.focus") ---@class VimFocus
local field = require("hyprvim.vim.field") ---@class VimField
local layers = require("hyprvim.vim.layers") ---@class VimLayers
local features = require("hyprvim.vim.features") ---@class VimFeatures
local commands = require("hyprvim.vim.commands") ---@class VimCommands
local Window = require("hyprvim.hypr.window") ---@class HyprVimWindow
local App = require("hyprvim.hypr.app") ---@class HyprVimApp

local function setup(Config)
  Window.init(Config)
  local problems = App.init(Config)
  if not (Config.notifications.all or Config.notifications.warnings) then return end
  for _, problem in ipairs(problems) do
    -- Hypr.notify goes through hyprctl, which cannot connect yet while Hyprland starts.
    hl.notification.create({ text = "HyprVim: " .. problem, icon = "warning", timeout = 15000 })
  end
end

-- stylua: ignore
--- @class Vim
local Vim = {
  setup       = setup,
  exit        = exit,
  focus       = focus,
  field       = field,
  layers      = layers,
  -- lib
  count       = lib.count,
  motion      = lib.motion,
  line_motion = lib.line_motion,
  hypr        = lib.hypr,
  -- features
  marks       = features.marks,
  registers   = features.registers,
  find        = features.find,
  find_char   = features.find_char,
  replace     = features.replace,
  surround    = features.surround,
  -- commands
  command     = commands.command,
  editor      = commands.editor,
}

return Vim
