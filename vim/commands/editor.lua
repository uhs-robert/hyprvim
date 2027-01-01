-- vim/commands/editor.lua
-- Delegate to scripts/vim-open-editor via a non-blocking exec dispatch.
-- The selection is read here, where an edit can tell it from none. A terminal is left to the script, which copies with
-- the terminal's own key. The paste and the process management happen in the script subprocess.

local Hypr = require("hyprvim.hypr") ---@class HyprVimHyprland
local Config = require("hyprvim.config") ---@class HyprVimConfigModule
local Window = require("hyprvim.hypr.window") ---@class HyprVimWindow
local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local Count = require("hyprvim.vim.lib.count") ---@class VimCount
local Utils = require("hyprvim.lib.utils") ---@class HyprVimUtils
local VisualEdit = require("hyprvim.vim.features.visual") ---@class VisualEdit

--- @class EditorModule
local Editor = {}

local _dir = debug.getinfo(1, "S").source:sub(2):match("(.*/)") or "./"
local SCRIPT = _dir .. "../../scripts/vim-open-editor"

---@class EditorOpenOpts
---@field copy_selected boolean|nil  copy the active selection into the scratch file before opening
---@field insert_mode boolean|nil  start the editor in INSERT mode
---@field ext         string|nil   file extension for syntax highlighting (e.g. "md", "py")
---@field after_submap string|nil  if set, dispatch to this submap once the editor exits

---Write the text for the editor to a file that the script reads and removes.
---@param text string
---@return string|nil  nil when it cannot be written
local function write_text(text)
  local path = Utils.tmp_path("editor-text")
  local file = io.open(path, "w")
  if not file then return nil end
  -- A full disk can show only at the close.
  local is_written = file:write(text)
  local is_closed = file:close()
  if is_written and is_closed then return path end
  os.remove(path)
  return nil
end

---Whether a mode of HyprVim is on. Not in one of the user's own submaps, and not with none.
---@return boolean
local function is_mode_on() return Submap.registry[Submap.active()] ~= nil end

---Run the script. A mode that is on is left first, so that typing reaches the editor.
---@param args string[]
---@param after_submap string|nil
local function run_script(args, after_submap)
  if is_mode_on() then Submap.reset() end
  local cmd = table.concat(args, " ")
  if after_submap then
    Hypr.cmd_then_dispatch(cmd, string.format('hl.dsp.submap("%s")', after_submap))()
  else
    Hypr.exec(cmd)
  end
end

---Open a floating terminal editor on a scratch file, which vim-open-editor pastes back once saved.
---@param opts EditorOpenOpts|nil
function Editor.open(opts)
  opts = opts or {}
  local copy_selected = opts.copy_selected ~= false
  local ext = opts.ext or "md"
  -- stylua: ignore
  local args = { SCRIPT,
    "--term",   Config.applications.terminal,
    "--editor", Config.applications.editor,
    "--ext",    ext,
  }
  -- The script starts later, when another window can have the focus.
  local source = hl.get_active_window()
  if source then args[#args + 1] = "--window address:" .. source.address end
  local is_terminal = Window.is_terminal()
  if is_terminal then args[#args + 1] = "--terminal" end
  if opts.insert_mode then args[#args + 1] = "--insert-mode" end

  if copy_selected and not is_terminal then
    return VisualEdit.take_selection(not is_mode_on(), function(selected)
      if selected then
        local path = write_text(selected)
        -- An empty editor would paste over the selection.
        if not path then return is_mode_on() and Hypr.normal() end
        args[#args + 1] = "--from " .. Utils.sh_escape(path)
      end
      run_script(args, opts.after_submap)
    end)
  end
  if copy_selected then args[#args + 1] = "--copy-selected" end
  run_script(args, opts.after_submap)
end

---Build a bind action that opens the editor on the current selection,
---returning to NORMAL when it exits.
---@param opts { insert?: boolean }|nil
---@return fun()
function Editor.open_from_submap(opts)
  return function()
    Count.clear()
    Editor.open({ copy_selected = true, insert_mode = (opts and opts.insert) or false, after_submap = "NORMAL" })
  end
end

return Editor
