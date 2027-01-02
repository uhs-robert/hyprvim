## Configuration

This section assumes that you have installed to the [default location per the installation instructions](https://github.com/uhs-robert/hyprvim/tree/main#-installation).

HyprVim can be configured via an optional `opts` table that you may pass when calling the `setup()` function.

All [default options are listed here](https://github.com/uhs-robert/hyprvim/tree/main#️-configuration) and the [raw config code can be found here](../../config.lua).

## Option Groups

### `keys`

Controls the chords used to enter and exit HyprVim.

- `leader` defaults to `SUPER`
- `activate` defaults to `V`
- `navigate` defaults to `SHIFT + V`; `false` sets no bind, and neither does a key that `activate` or `exit` already uses
- `exit` defaults to `ESCAPE`

The activation chord starts NORMAL mode from Hyprland, or NAVIGATE mode in an [app set to it](#apps). The navigate chord, `SUPER + SHIFT + V`, starts NAVIGATE mode in any app, also from NORMAL. The exit chord leaves HyprVim entirely.

`V` is mnemonic for Vim mode, but some setups already bind `SUPER + V` to clipboard history. If the chord does nothing after install, it is taken by something else. Set `activate` to any free key:

```lua
require("lua/plugins/hyprvim").setup({ keys = { activate = "ESCAPE" } })
```

### `applications`

Controls the external programs HyprVim launches.

- `terminal` is used for prompts, the help viewer, and the open-editor flow
- `term_flags` lets you override terminal launch flags (useful for terminals not covered by the built-in table)
- `lock` is the command run by `:lock`
- `editor` is the editor launched by the open-editor feature

### `apps`

Sets how much HyprVim takes over in an app, by its exact window class. `hyprctl clients` shows the class of every open window.

```lua
require("lua/plugins/hyprvim").setup({
  apps = {
    firefox = "off",
    ["my-file-manager"] = { mode = "navigate" },
  },
})
```

- `use = "manual"` (default) enters a mode when you press the shortcut
- `use = "off"` never takes keys in the app: the shortcuts go to the app, and moving the focus to it exits HyprVim. Your own binds that call HyprVim, such as a mark jump, still work. `firefox = "off"` is short for `firefox = { use = "off" }`
- `mode = "normal"` (default) or `mode = "navigate"` is the mode that suits the app, see [Navigate Mode](03_Modes.md#-navigate-mode)
- `start = "shortcut"` (default) waits for the shortcut. `start = "focus"` also starts the mode when a window of the app gets the focus, and works only with `mode = "navigate"`, e.g. `thunar = { mode = "navigate", start = "focus" }`. See [Starting NAVIGATE with the focus](03_Modes.md#starting-navigate-with-the-focus) before you turn it on

Thunar, Nautilus, Nemo, Dolphin and PCManFM-Qt are set to `navigate` out of the box. An unknown value shows a warning and is ignored.

> [!TIP]
> Hyprland gets a key before the app does, so HyprVim hides its shortcut from Vim extensions. If you use DesertFox in Firefox, or DesertBird in Thunderbird or Betterbird, set those apps to `off`. HyprVim cannot see which extensions are installed, so it does not do this for you.

Terminals stay on `manual`. NORMAL sends them raw Vim keys for motions, but its edit keys still send GUI shortcuts such as `Ctrl+X`. If you use your shell's vi mode instead, set your terminal to `off`, e.g. `kitty = "off"`.

### `terminal_classes`

HyprVim treats terminals differently: it sends them raw Vim keys for motions, and the [editor keys](04_Advanced.md#%EF%B8%8F-edit-text-in-vimnvim) copy and paste in them with `CTRL+SHIFT`, because `CTRL+C` would interrupt the program that runs there. Yanking is not covered yet: `y` still sends `CTRL+C`, which interrupts the program.

The editor keys are untested in xterm and urxvt, which by default do not copy with `CTRL+SHIFT+C`, so the key may interrupt the program there. Map `CTRL+SHIFT+C` and `CTRL+SHIFT+V` to copy and paste in them, or do not use the editor keys in them.

A window counts as a terminal when its program is one HyprVim knows, whatever its window class, so `kitty --class my-monitor` is still a terminal. Those programs are Alacritty, Contour, cool-retro-term, Deepin Terminal, foot, Ghostty, GNOME Console, GNOME Terminal, kitty, Konsole, LXTerminal, MATE Terminal, Ptyxis, QTerminal, Rio, urxvt, WezTerm, Xfce Terminal and xterm.

For a terminal that is not one of them, add its window class to `terminal_classes`. The list replaces the built-in classes, so include every class you need. Leaving a class out does not stop a known terminal program from counting.

```lua
require("lua/plugins/hyprvim").setup({
  terminal_classes = { "kitty", "foot", "st-256color" },
})
```

### `notifications`

Controls desktop notifications.

- `all = true` enables every notification category
- `marks` shows mark events
- `warnings` shows recoverable warnings
- `errors` shows hard failures

### `prompt`

Controls the prompt bar used by `:`, `/`, `?`, `R` and the tag or function name of a [surround](04_Advanced.md#-surround).

- `frontend = "terminal"` (default) opens the bar in your terminal. `frontend = "quickshell"` hands it to your running Quickshell config over IPC, through `which_key.quickshell_ipc`, and falls back to the terminal when no instance answers. See [Quickshell Prompt](03_Modes.md#-quickshell-prompt)
- `completion_menu = true` opens an [fzf](https://github.com/junegunn/fzf) menu listing every command with its description; the bar grows for the menu and shrinks back on selection. A second `Tab` completes arguments, listing live workspaces and monitors where they apply and showing the accepted values otherwise
- `completion_menu = false`, or fzf not installed, falls back to cycling through prefix matches
- `completion_height` is the pixel height the bar grows to (default 400)
- `completion_menu` and `completion_height` only apply to the terminal bar
- `history = true` recalls earlier entries with the arrow keys. Each prompt keeps its own file under `$XDG_STATE_HOME/hyprvim/history`, trimmed to `history_size` entries (default 200). The command bar only records entries it recognises, so a typo is not offered back

### `updates`

> [!NOTE]
> Does not apply to users who install from the AUR. Updates are handled by your package manager.

For user who manually install, controls the self-update channel.

- `stable` uses the latest GitHub release
- `nightly` tracks git HEAD
- `off` disables update checks
- Any other string pins a release tag or commit SHA

### `which_key`

Controls the WhichKey HUD. The WhichKey applies to HyprVim submaps as well as your own custom submaps.

- `enabled` turns the HUD on or off
- `frontend` picks the renderer: `"eww"` (default) or `"quickshell"`
- `quickshell_ipc` is the command prefix used to reach Quickshell (default `"qs ipc"`); the Quickshell prompt uses it too
- `delay_ms` controls how quickly the HUD appears
- `vim_delay_ms` gives operator-pending submaps a separate delay
- `position` anchors the panel
- `auto_show.disabled` suppresses specific submaps
- `auto_show.enabled` whitelists only the listed submaps

### `keymaps`

Use `keymaps` to override or extend built-in binds. The entries are evaluated inside `hyprland.lua`, so local helper functions are in scope.

```lua
require("lua/plugins/hyprvim").setup({
  keymaps = {
    NORMAL = {
      { "w", function() my_custom_word() end, { desc = "custom word" } },
      { "SUPER + X", function() my_extra_action() end, { desc = "extra action" } },
    },
  },
})
```

Matching keys replace the built-in bind. In a mode such as `NORMAL`, spell the key as the built-in bind does, or both run. In a menu that waits for a key, such as `GOTO` or `DELETE`, other spellings such as `shift+t` or `CONTROL + x` replace it too. A modifier with a side, such as `SHIFT_L`, and a key given as `code:` never replace a built-in bind: both run. New keys are appended. Give a bind a `desc` to see it in the which-key HUD and the [key list](02_Basics.md#-the-key-list). The HUD of `MARKS`, `DELETE-MARK` and `REGISTERS`, and of `SET-MARK` once a mark is set, shows the saved marks and registers instead of the binds, so a bind there appears only in the key list.

In a menu, a key you add no longer cancels the command. It only runs your action, which then has to leave the menu if it should close. HyprVim sees only the keys in `keymaps`: if you bind a key that [cancels](02_Basics.md#-cancelling-a-command) with `submap_universal`, or in a submap of the same name that you define yourself, a press in a menu runs your bind and also cancels. A key given as `code:` is taken for the one that a US keyboard has there. On another layout it can cancel as well, and the key that it was taken for then leaves the menu open. With `SHIFT_L` or another modifier with a side, the same key with the other side still cancels.

### `commands`

Use `commands` to add or override `:` commands.

```lua
require("lua/plugins/hyprvim").setup({
  commands = {
    browser = function() hl.dispatch(hl.dsp.exec_cmd("firefox")) end,
    files = function() hl.dispatch(hl.dsp.exec_cmd("thunar")) end,
  },
})
```

### `auto_insert`

With `auto_insert = true`, a text field that gets the focus in NAVIGATE switches HyprVim to INSERT, and leaving the field brings NAVIGATE back. It is off by default and needs Hyprland 0.57 or newer. In the field, `ESC` gives NORMAL. See [INSERT and NORMAL in text fields](03_Modes.md#insert-and-normal-in-text-fields) for how it behaves and where it does not work. A small helper program tells HyprVim about the fields:

- The helper registers as your input method, and Wayland allows only one. Leave this off if you type with fcitx or ibus. When one of them is already running, HyprVim says so and works as before. When HyprVim starts first, the other one does not work.
- On a git install HyprVim compiles the helper in the background, the first time and after an update. That needs `cc`, `pkg-config`, `wayland-scanner` and the `wayland-client` headers: `gcc`, `pkgconf` and `wayland` on Arch. The helper also needs `flock` to run, part of `util-linux`. If something is missing or the build fails you get one notification, and everything else keeps working. The Nix package comes with the helper built and `flock` included.
- Hyprland sends an input method the text around the cursor if the app shares it, and some apps may do so in password fields. The helper ignores that text. It never stores it or passes it on, and it reports only that a field got or lost the focus.

### `enable_debug`

Turns on verbose logging to the system journal. Useful when you need to inspect failure paths.

### `max_count`

Sets the upper bound for count accumulation. Counts above this are clamped.

### `close_handler`

A custom handler that replaces HyprVim's window close behavior for `:q`, `:q!`, `:wq`, `:qa`, `:qa!`, and `:only`. When configured, HyprVim calls the handler instead of performing the close itself; the handler is responsible for closing the windows.

The handler receives two arguments: `addresses` (a list of Hyprland window addresses like `"0x1234abcd"`) and `kill` (a boolean; true for force kill, false for graceful close).

Leave it nil (the default) for normal behavior.

```lua
require("lua/plugins/hyprvim").setup({
  close_handler = function(addresses, kill)
    for _, addr in ipairs(addresses) do
      local action = kill and hl.dsp.window.kill or hl.dsp.window.close
      hl.dispatch(action({ window = "address:" .. addr }))
    end
  end,
})
```

## Related Features

### WhichKey

WhichKey is enabled from the `which_key.enabled` option. Requires `eww`, or Quickshell with `which_key.frontend = "quickshell"`.

See [WhichKey](05_WhichKey.md) for setup and styling details.

### Mode Indicator

HyprVim does not ship a mode indicator. Use the one provided by Waybar if you want a status-bar indicator:

- [Waybar Hyprsubmap Indicator](https://github.com/uhs-robert/hyprvim/tree/main/extras/waybar)

### Extras

HyprVim also includes optional extras for a broader desktop workflow:

- [Hyprland Basics](https://github.com/uhs-robert/hyprvim/tree/main/extras/hyprland-basics)
- [Keyboard-driven Mouse Control](https://git.sr.ht/~brocellous/wl-kbptr)
- [Web Browser Vim Navigation](https://github.com/uhs-robert/hyprvim/tree/main/extras/vimium)

See [all extras](https://github.com/uhs-robert/hyprvim/tree/main/extras) for the full list.

<div align=right><a href="02_Basics.md"><i>>> Next: Go to Basics</i></a></div>
