-- keys/submaps/vim-replace-char.lua
-- R-CHAR submap: overwrite [count] chars under the cursor with the pressed key.

local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local vim = require("hyprvim.vim") ---@class Vim
local CharCapture = require("hyprvim.keys.submaps.char-capture")

CharCapture.define({
  name = "R-CHAR",
  on_char = function(char) vim.replace.character(char) end,
  on_cancel = function()
    vim.count.clear()
    Submap.enter("NORMAL")
  end,
})
