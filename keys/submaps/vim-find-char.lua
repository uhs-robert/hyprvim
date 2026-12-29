-- keys/submaps/vim-find-char.lua
-- F-CHAR submap: takes the character of f/F/t/T, and holds the keys until the caret has reached it.

local vim = require("hyprvim.vim") ---@class Vim
local CharCapture = require("hyprvim.keys.submaps.char-capture")

CharCapture.define({
  name = "F-CHAR",
  on_char = vim.find_char.take,
  on_cancel = vim.find_char.cancel,
  exit_vim = vim.find_char.exit_vim,
  on_exit = vim.find_char.on_mode_exit,
})
