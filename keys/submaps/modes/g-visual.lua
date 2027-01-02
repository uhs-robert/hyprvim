-- keys/submaps/modes/g-visual.lua

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local vim = require("hyprvim.vim") ---@class Vim
local common = require("hyprvim.keys.submaps.common")

---Back to VISUAL with the motion. On key-up Hyprland runs a bind that sends keys once more, and an `I` or `A` typed in
---between has entered INSERT by then.
local function visual()
  if Submap.current == "G-VISUAL" then Submap.enter("VISUAL") end
end

Submap.define({
  name = "G-VISUAL",
  operator = true,
  escape = "VISUAL",
  back = "previous",
  catchall = "cancel",
  binds = {
    -- stylua: ignore start
    { "e",         function() vim.motion.prev_word_end(true) visual() end, "Prev end of word" },
    { "g",         function() vim.motion.goto_line("gg", true) visual() end, "First line" },
    { "SHIFT + g", function() vim.motion.goto_line("G", true)  visual() end, "Last line"  },
    { "s",         vim.surround.ask_for_selection, "Surround" },
    { "n",         vim.editor.open_from_submap(),                  "Edit in Vim (Normal)" },
    { "i",         vim.editor.open_from_submap({ insert = true }), "Edit in Vim (Insert)" },
    table.unpack(common.footer()),
    -- stylua: ignore end
  },
}).setup()
