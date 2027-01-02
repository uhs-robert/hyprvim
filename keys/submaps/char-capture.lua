-- keys/submaps/char-capture.lua
-- Submaps that take one typed character for a command, as after `r` or `f` (US layout).

local Bind = require("hyprvim.lib.bind") ---@class HyprVimBindLib
local Submap = require("hyprvim.lib.submap") ---@class HyprVimSubmap
local common = require("hyprvim.keys.submaps.common")

local CharCapture = {}

---@param spec { name: string, on_char: fun(char: string, mods: string, key: string), on_cancel: fun(), exit_vim?: fun(), on_exit?: fun(ctx: SubmapContext) }  on_char: gets the typed character and the chord that typed it
function CharCapture.define(spec)
  Submap.define({
    name = spec.name,
    operator = true,
    escape = spec.on_cancel,
    on_exit = spec.on_exit,
    catchall = "cancel",
    binds = function()
      local rows = common.exit_rows()
      for _, row in ipairs(rows) do
        row[2] = spec.exit_vim or row[2]
      end
      for _, typed in ipairs(Bind.typed_characters()) do
        table.insert(rows, { typed.chord, function() spec.on_char(typed.char, typed.mods, typed.key) end })
      end
      return rows
    end,
  }).setup()
end

return CharCapture
