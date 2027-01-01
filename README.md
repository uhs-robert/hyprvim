<p align="center">
  <img
    src="./assets/logo.png"
    width="auto" height="128" alt="logo" />
</p>
<hr/>
<p align="center">
  <a href="https://github.com/uhs-robert/hyprvim/stargazers"><img src="https://img.shields.io/github/stars/uhs-robert/hyprvim?colorA=192330&colorB=khaki&style=for-the-badge&cacheSeconds=4300" alt="Stargazers"></a>
  <a href="https://github.com/uhs-robert/hyprvim/issues"><img src="https://img.shields.io/github/issues/uhs-robert/hyprvim?colorA=192330&colorB=skyblue&style=for-the-badge&cacheSeconds=4300" alt="Issues"></a>
  <a href="https://github.com/uhs-robert/hyprvim/contributors"><img src="https://img.shields.io/github/contributors/uhs-robert/hyprvim?colorA=192330&colorB=8FD1C7&style=for-the-badge&cacheSeconds=4300" alt="Contributors"></a>
  <a href="https://github.com/uhs-robert/hyprvim/network/members"><img src="https://img.shields.io/github/forks/uhs-robert/hyprvim?colorA=192330&colorB=C799FF&style=for-the-badge&cacheSeconds=4300" alt="Forks"></a>
  <a href="https://github.com/uhs-robert/hyprvim/releases"><img src="https://img.shields.io/github/v/release/uhs-robert/hyprvim?colorA=192330&colorB=6DDFA0&style=for-the-badge&cacheSeconds=4300" alt="Latest Release"></a>
  <a href="https://discord.gg/Kr5JrhVR8R"><img src="https://img.shields.io/badge/Discord-Join-5865F2?colorA=192330&colorB=b4befe&style=for-the-badge" alt="Discord"></a>
</p>

## 🌅 Overview

**HyprVim** brings the power of Vim keybindings and motions to your Hyprland desktop environment.

<https://github.com/user-attachments/assets/fe3abc89-bc03-4748-925b-341bbe4686e6>

<p align=center><i>Think of it as a lightweight, system-wide Vim mode for all of your applications.</i></p>

---

> [!IMPORTANT]
> HyprVim now targets Hyprland's Lua plugin/configuration flow.
>
> If you still need the old Hyprland `.conf` format, use the [`legacy-conf`](https://github.com/uhs-robert/hyprvim/tree/legacy-conf) branch. New features and fixes target the Lua version.

## ✨ Features

> **📚 Full Reference:** For a complete, searchable reference of all features, visit the [Guide](./docs/guide/00_README.md).
>
> **📰 Latest News:** For the latest release information, visit the [News](./NEWS.md).

Built on Hyprland’s native submap system, uses standard GUI application keyboard shortcut macros to emulate Vim-style navigation and text editing.

- **🚦 Vim Modes** - `NORMAL`, `INSERT`, `VISUAL`, `V-LINE`, `NAVIGATE`, and `COMMAND` modes
- **📁 Navigate Mode** - Move around file explorers, menus and dropdowns, open (`l`) and go to the parent folder (`h`), select one by one (`SPACE`), and copy (`y`), cut (`x`), paste (`p`) and trash (`d`) files
- **🎛️ Per-App Setting** - Turn HyprVim `off` in an app, or pick the mode that the shortcut enters there
- **🧭 Navigation** - Character (`hjkl`), word (`w/b/e`), line (`0/$`), paragraph (`{}`), page (`Ctrl+d/u`), document (`gg/G`)
- **✂️ Operators** - Delete (`d`), change (`c`), yank (`y`) with motion and text object support
- **📝 Text Objects** - Inner/around word (`iw/aw`), inner/around paragraph (`ip/ap`)
- **🎁 Surround** - Put text in brackets, quotes, tags or function calls as vim-surround does (`ysiw"`, `yss)`, `S` in visual mode). `gs` is a shortcut for the word or the selection, where Vim sleeps
- **🔢 Count Support** - Repeat motions and operators (e.g., `5j`, `2dd`, `d3w`, `2yiw`)
- **📌 Marks** - Save and jump to positions across workspaces/monitors (`m{mark}`, `` `{mark} ``, `''` for last window)
- **📋 Registers** - Multi-clipboard with named (`"a-z`) and special registers (`"0`, `"_`, `"/`)
- **🔍 Find/Search** - Character on the line (`f/F/t/T`, repeat with `;` and `,`) and search in the document (`/`, `?`, `*`, `#`) with next/previous (`n/N`)
- **🔄 Replace** - Character (`r`) and string replacement (`R`)
- **↩️ Undo/Redo** - Standard undo/redo (`u`, `Ctrl+r`)
- **⌨️ Command Mode** - Execute commands (`:w`, `:q`, `:split`, `:float`, `:workspace`, `:reload`, etc.)
- **🗺️ Which-Key HUD** - Shows all keybinds for submaps on entry. Press `SPACE` to toggle, or `?` in `NAVIGATE` and `NAV-SELECT` (requires `eww` or Quickshell)
- **Open Vim/Nvim Anywhere** - Press `SUPER + N`, or `gn` (`gi` to start in INSERT), in NORMAL or visual mode to open selected text in Vim/Nvim for complex editing. Save/close to paste. Unlike Vim, `gn` does not select a search match and `gi` does not return to the last insert.

> [!WARNING]
> Just like real Vim, you also need to know how to exit HyprVim: press `SUPER + ESC` or `SUPER + V` again

<details>
<summary><h3>🍭 Extras</h3></summary>
<br>

[All extra configs](extras/) for a better global Vim experience.

To use the extras, refer to their respective documentation.

<!-- extras:start -->

| Tool            | Description                                                               | Extra                                              |
| --------------- | ------------------------------------------------------------------------- | -------------------------------------------------- |
| Hyprland Basics | Hyprland keymap kickstart config for HyprVim (Resize, Move, Windows, etc) | [extras/hyprland-basics](extras/hyprland-basics)   |
| Keyd            | System-wide key remaps and tap/hold layers                                | [extras/keyd](extras/keyd)                         |
| Thunderbird     | Keybinds for Vim driven navigation                                        | [extras/thunderbird](extras/thunderbird)           |
| Tridactyl       | Vim-style navigation for Firefox (advanced)                               | [extras/tridactyl](extras/tridactyl)               |
| Vimium          | Vim-style navigation for web browsers (basic)                             | [extras/vimium](extras/vimium)                     |
| Quickshell      | Reference Quickshell components for the WhichKey HUD and the prompt bar   | [extras/quickshell](extras/quickshell)             |
| Waybar Submap   | Waybar submap visual Indicator                                            | [extras/waybar](extras/waybar)                     |
| WhichKey        | WhichKey like display built using `eww` or Quickshell to see keybinds     | [docs/guide/whichkey](./docs/guide/05_WhichKey.md) |
| Wl-kbptr        | Keyboard-driven mouse cursor control on Wayland                           | [wl-kbptr](https://git.sr.ht/~brocellous/wl-kbptr) |

If you'd like an extra config added, raise a feature request or put one together and send a pull request.

<!-- extras:end -->
</details>

## 📦 Installation

### Prerequisites

| Name                                           | Description                                                     |
| ---------------------------------------------- | --------------------------------------------------------------- |
| [Hyprland](https://github.com/hyprwm/Hyprland) | Wayland compositor                                              |
| `wl-clipboard`                                 | Wayland clipboard utilities (`wl-copy`, `wl-paste`)             |
| A terminal emulator                            | For the `command-mode`, `replace-mode`, `find-mode`, and `help` |
| `eww` _(optional)_                             | Widget system for the which-key HUD (`frontend = "eww"`)        |
| `quickshell` _(optional)_                      | Which-key HUD and prompt renderer (`frontend = "quickshell"`)   |
| `jq` _(optional)_                              | Required by the which-key HUD, `gh` and manual-install updater  |
| `lua` _(optional)_                             | Required by the which-key HUD and `gh`; 5.2 or later, or LuaJIT |
| `socat` _(optional)_                           | Required by the which-key HUD daemon                            |
| C compiler, `pkg-config`, `flock` _(optional)_ | Build and run the helper for `auto_insert` on git installs      |

### AUR Install (Coming Soon)

> [!WARNING]
> HyprVim is currently installed manually.
>
> AUR package is planned. Arch users who prefer package-manager ownership should wait.
>
> Due to the ongoing malware issue on the AUR, this is delayed till the AUR allows registrations once again.

Once the package is published, install `hyprvim` from the AUR with your preferred helper:

```bash
paru -S hyprvim
# or
yay -S hyprvim
```

Create a shim in your Hyprland lua plugins directory:

```bash
mkdir -p ~/.config/hypr/lua/plugins/hyprvim

cat > ~/.config/hypr/lua/plugins/hyprvim/init.lua <<'EOF'
-- Hyprvim bootstrap
local chunk, err = loadfile('/usr/share/hyprvim/init.lua')

if not chunk then
  error(err)
end

return chunk()
EOF
```

Then continue with [Load HyprVim](#load-hyprvim).

### Nix / Home Manager

HyprVim provides a Nix flake and Home Manager module.

Add HyprVim to your flake inputs:

```nix
inputs.hyprvim = {
  url = "github:uhs-robert/hyprvim";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

Then import the Home Manager module:

```nix
{ inputs, ... }:

{
  imports = [
    inputs.hyprvim.homeManagerModules.default
  ];

  programs.hyprvim = {
    enable = true;

    # Optional: installs dependencies for the WhichKey HUD
    whichKey.enable = true;
  };
}
```

The module installs HyprVim to:

```text
~/.config/hypr/lua/plugins/hyprvim
```

so it can be loaded normally from `hyprland.lua`:

```lua
require("lua/plugins/hyprvim").setup({
    -- your HyprVim configuration
})
```

The module always installs `jq` and `lua` for the `gh` key list, and `wl-clipboard` for clipboard access. When `whichKey.enable = true`, it also installs `eww` and `socat` for the WhichKey HUD.

### Manual Install

Manual git-checkout installs also need `git`, `curl`, and `jq` for the built-in updater. Update notifications use `notify-send` when available and fall back to a passive Hyprland notification.

Install HyprVim to `~/.local/share` and create a shim in your Hyprland lua plugins directory:

```bash
git clone https://github.com/uhs-robert/hyprvim \
  ~/.local/share/hyprland/lua/plugins/hyprvim

mkdir -p ~/.config/hypr/lua/plugins/hyprvim

cat > ~/.config/hypr/lua/plugins/hyprvim/init.lua <<'EOF'
-- Hyprvim bootstrap
local path = os.getenv('HOME')
  .. '/.local/share/hyprland/lua/plugins/hyprvim/init.lua'

local chunk, err = loadfile(path)

if not chunk then
  error(err)
end

return chunk()
EOF
```

### Load HyprVim

Add HyprVim to your `~/.config/hypr/hyprland.lua`:

```lua
require("lua/plugins/hyprvim").setup()
```

> [!TIP]
> You may also pass a table of [configuration settings](#️-configuration) to customize your experience.

Save and reload your Hyprland config:

```bash
hyprctl reload
```

> [!TIP]
> **Verify installation**: Press `SUPER + V` and you should enter **NORMAL** mode.

If `SUPER + V` does nothing after install, it is taken by something else in your config. Set `activate` to any free key:

```lua
require("lua/plugins/hyprvim").setup({ keys = { activate = "ESCAPE" } })
```

## 🔄 Staying Updated

Package-managed installs handle updates through pacman or your AUR helper. Update HyprVim as you would any package in your package manager.

For git-checkout installs, HyprVim checks for updates on every Hyprland reload and notifies you via your desktop notification daemon. Clicking the notification applies the update and reloads automatically.

Manual git-checkout users can also run `:update` at any time from NORMAL mode to apply manually. Package-managed installs should use pacman or an AUR helper instead.

The default channel is `"stable"` (latest GitHub release). Configure it in your `setup()` call:

```lua
updates = {
  channel = "stable",   -- latest release (default)
  -- channel = "nightly",  -- git HEAD
  -- channel = "v1.2.3",   -- pinned release tag
  -- channel = "abc1234",  -- pinned commit SHA
  -- channel = "off",      -- disable update checks
},
```

> [!NOTE]
> Update notifications require `notify-send` (libnotify) and a compatible notification daemon (dunst, mako, or swaync).
>
> Without one of those, manual git-checkout installs show a passive Hyprland notification instead and you must use `:update` to apply.

## 🚀 Usage

> **📚 Full Reference:** For a complete usage guide, visit the [Guide](./docs/guide/00_README.md).

### Quick Start

Press `SUPER + V` (or your configured leader key + activation key) to enter **NORMAL** mode.

#### Basic Workflow

1. **Enter NORMAL mode**: `SUPER + V`
2. **See the keybindings**: Press `SPACE` for the WhichKey HUD of the current mode, or read the [Guide](./docs/guide/00_README.md)
3. **Navigate**: Use `hjkl`, `w`, `b`, `e` to move around
4. **Select text/items**: Press `v` for visual mode, then navigate to select
5. **Edit**: Use operators like `d`, `c`, `y` with motions or in visual mode
6. **Return to insert**: Press `i`, `a`, or other insert commands
7. **Exit Vim mode**: Press `SUPER + V` again or `SUPER + ESC`

In a file explorer, `SUPER + V` enters **NAVIGATE** mode instead. For a menu or a file dialog in any other app, press `SUPER + SHIFT + V`. With [`auto_insert`](./docs/guide/03_Modes.md#insert-and-normal-in-text-fields) on, a text field that gets the focus in NAVIGATE switches to INSERT, `ESC` there gives NORMAL, and leaving the field brings NAVIGATE back.

> **📖 Learn more:** [Navigate mode guide](./docs/guide/03_Modes.md#-navigate-mode)

### Marks

Save and jump to window positions across workspaces and monitors using `m{mark}` to set, `` `{mark} `` to jump. From the MARKS submap, use `=` to set and `-` to delete marks, or `'` / backtick again to jump to the last focused window.

> **📖 Learn more:** [Marks guide](./docs/guide/04_Advanced.md#-marks)

### Registers

Multi-clipboard management with named registers (`"a` - `"z`) and special registers (`""` unnamed, `"0` yank, `"_` black hole). Use `"{register}{operation}` (e.g., `"ayy` to yank to register a, `"ap` to paste from register a).

> **📖 Learn more:** [Registers guide](./docs/guide/04_Advanced.md#-registers)

### Commands

Press `:` in **NORMAL** or **NAVIGATE** mode to execute Vim-style commands. Common commands: `:w` (save), `:q` (quit), `:wq` (save & quit), `:split` (split window), `:float [on|off]` (floating), `:fullscreen [maximized|fullscreen]`, `:workspace <N|name:Web|empty>` (switch workspace), `:move_workspace N` (send window to workspace), `:move X Y` (nudge by pixels), `:monitor <dir|name>` (focus monitor), `:window class:firefox` (focus window), `:rename <name>` (rename workspace), `:special <name>` (scratchpad), `:swap <l|r|u|d>`, `:resize_width N`, `:opacity V` or `:opacity +0.1` (any window, not just the focused one), `:prop <name> <value>`, `:set <option> <value>` (any Hyprland option), `:group` (tabbed groups), `:marks`, `:reload`, `:update`, `:!cmd` (shell), `:silent !cmd` (launch detached). Full reference: `:help`, or `:help <command>` for one entry.

To see your keys, press `gh` in NORMAL or run `:help keys`. The list is built from the keys bound at that moment, your own keymaps included. In Vim `gh` starts Select mode, which HyprVim does not have.

> **📖 Learn more:** [Command Mode guide](./docs/guide/03_Modes.md#️-command-mode)

### Access to Common Keyboard Shortcuts Too

HyprVim includes pragmatic pass-through bindings in **NORMAL** mode for better GUI interaction: `TAB`, `SHIFT+TAB`, `RETURN`, `ALT+h/j/k/l` (sent as `ALT`+arrows), and `q` or `CTRL+C` (sent as `ESC`).

This enables dialog navigation without constantly switching to INSERT mode.

> [!WARNING]
> These may trigger unwanted actions in text editors. Use `i` to enter INSERT mode when editing text, or override bindings via the [`keymaps` option](#️-configuration).

## ⚙️ Configuration

HyprVim offers _many_ different options to choose from. Have fun customizing with `setup()`!

<details>
  <summary>🍦 Default Options</summary>
  <br>
<!-- config:start -->

```lua
require("lua/plugins/hyprvim").setup({
  keys = {
    leader = "SUPER",
    activate = "V",
    navigate = "SHIFT + V",                       -- NAVIGATE mode in any app; false for no bind
    exit = "ESCAPE",
  },
  applications = {
    terminal = "kitty",
    term_flags = nil,                             -- add entries here for custom terminal launch flags
    lock = "hyprlock",
    editor = "nvim",                              -- `vim` or `nvim`
  },
  apps = {                      -- By exact window class; other apps are { use = "manual", mode = "normal" }
    ["thunar"] = { use = "manual", mode = "navigate" },     -- add start = "focus" to start NAVIGATE by itself
    -- the same for Nautilus, Nemo, Dolphin and PCManFM-Qt
    -- firefox = "off",         -- HyprVim never takes keys here, e.g. with a Vim extension
  },
  notifications = {
    all = false,                -- Enable to bypass settings below and just enable all
    marks = false,
    warnings = true,
    errors = true,
  },
  prompt = {
    frontend = "terminal",      -- "terminal" or "quickshell" (draws the bar in your Quickshell config over which_key.quickshell_ipc)
    completion_menu = true,     -- Tab opens an fzf menu in the command bar; false cycles matches instead
    completion_height = 400,    -- Pixel height the bar grows to while the menu is open
    history = true,             -- Recall earlier entries with the arrow keys
    history_size = 200,         -- Entries kept per prompt
  },
  updates = {
    channel = "stable",         -- "stable" (latest release), "nightly" (git HEAD), "off", or a tag/commit SHA to pin
  },
  auto_insert = false,          -- INSERT instead of NAVIGATE while a text field has the focus; not with fcitx or ibus, see the Configuration guide
  enable_debug = false,
  max_count = 1000,
  -- close_handler = function(addresses, kill) ... end,  -- replace HyprVim's window close behavior
  which_key = {
    enabled = true,             -- This requires eww, or Quickshell with frontend = "quickshell"
    frontend = "eww",           -- "eww" or "quickshell" (sends the HUD to your Quickshell config over IPC)
    quickshell_ipc = "qs ipc",  -- Command prefix for Quickshell IPC, e.g. "qs -c myshell ipc"
    delay_ms = 0,               -- 0 = instant, else delayed a bit (200 gives you some breathing room)
    vim_delay_ms = 300,
    position = "bottom-right",
    auto_show = {
      disabled = {
        "NORMAL",
        "VISUAL",
        "V-LINE",
        "INSERT",
        "NAVIGATE",
        "NAV-VISUAL",
        "NAV-SELECT",
      },
      enabled = nil, -- nil enables all except those in disabled. You could make disabled = nil and then it would work the opposite.
    },
  },
  -- keymaps = {
  --   NORMAL = {
  --     { "w", function() my_fn() end, { desc = "My word" } }, -- override a built-in bind
  --     { "SUPER + x", function() end },                       -- add a new bind
  --   },
  -- },
  -- commands = {
  --   browser = function() hl.dispatch(hl.dsp.exec_cmd("firefox")) end, -- add a new :command
  --   q       = function() my_custom_quit() end,                        -- override a built-in
  -- },
})
```

<!-- config:end -->
</details>

> **📖 Learn more:** [Configuration guide](./docs/guide/01_Configuration.md)

## 🗑️ Uninstalling

For AUR installs, remove the package and the Hyprland plugin shim:

```bash
paru -R hyprvim
# or
yay -R hyprvim

rm -rf ~/.config/hypr/lua/plugins/hyprvim
hyprctl reload
```

For manual git-checkout installs, remove the shim and cloned plugin directory:

```bash
rm -rf ~/.config/hypr/lua/plugins/hyprvim
rm -rf ~/.local/share/hyprland/lua/plugins/hyprvim
hyprctl reload
```

> [!NOTE]
> Any temporary files created by HyprVim for state management are automatically cleaned up on reboot.

## 🤔 Where is the Visual Mode Indicator and WhichKey?

### Mode Indicator (Waybar)

To see which Vim mode you're currently in, add the [Hyprland submap module](/extras/waybar) to your Waybar configuration.

This displays the active submap in your status bar.

### WhichKey

WhichKey requires `eww` to display, or Quickshell with `which_key.frontend = "quickshell"`. It is an optional feature that is **enabled by default** and needs one of those two installed.

We **highly recommend using WhichKey** to learn the keybindings. It also displays active marks and works with your other submaps too.

You can find the demo and setup instructions [in the Guide for WhichKey](./docs/guide/05_WhichKey.md).

### More Extras

On that note, check out [all the extras too](/extras)! This is just the tip of the iceberg, you never know what you might find.

## ⚠️ Known Limitations

- No macros
- No visual block mode (`Ctrl+v` or `Ctrl+q`)
- Limited text object support (word and paragraph only)
- Registers/marks are stored in tmpfs (not persistent across reboots)
- Search (`/`, `?`, `*`, `#`) uses the application's find dialog
- Effectiveness depends on application supporting standard keyboard shortcuts

> [!WARNING]
> HyprVim is designed for **GUI applications first**. Terminals behave differently.
>
> Terminals often use [a different set of keyboard shortcuts](https://gist.github.com/tuxfight3r/60051ac67c5f0445efee) so motions may not work as expected.
>
> However shells (bash, zsh, etc) usually ship a `vi mode`. Try using that instead.
>
> If you must use it in the shell, some actions _may_ work but your mileage will vary.

## 📏 Extending HyprVim

### Overriding or Adding Keybinds

Pass a `keymaps` table to `setup()` to override or extend the binds in any built-in submap.

Entries where a key matches a built-in bind will replace them; new keys are appended.

```lua
require("lua/plugins/hyprvim").setup({
  keymaps = {
    NORMAL = {
      { "w", function() my_custom_word() end, { desc = "custom word" } },  -- override built-in w
      { "SUPER + X", function() my_extra_action() end },                   -- add a new bind
      { "SUPER + M", hl.dsp.submap("my-submap"), { desc = "my submap" } }, -- or add a submap dispatch shortcut to one of your own
    },
    VISUAL = {
      { "y", function() my_custom_yank() end, { desc = "custom yank" } },
    },
  },
})
```

Because `keymaps` are evaluated at `setup()` call time, inside your `hyprland.lua`, any functions that you have defined there are in scope.

The main built-in submap names (Waybar shows the others as you enter them): `"NORMAL"`, `"VISUAL"`, `"V-LINE"`, `"INSERT"`, `"GOTO"`, `"G-VISUAL"`, `"NAVIGATE"`, `"NAV-VISUAL"`, `"NAV-SELECT"`.

### Adding Custom Commands

Pass a `commands` table to `setup()` to add new `:commands` or override built-ins.

```lua
require("lua/plugins/hyprvim").setup({
  commands = {
    browser  = function() hl.dispatch(hl.dsp.exec_cmd("firefox")) end,
    files    = function() hl.dispatch(hl.dsp.exec_cmd("thunar")) end,
    myaction = function() hl.exec_cmd("my-script") end,
  },
})
```

Custom commands appear in tab-completion alongside the built-in ones. Give one a description and arguments with the table form:

```lua
require("lua/plugins/hyprvim").setup({
  commands = {
    scratch = {
      function(args) hl.dispatch(hl.dsp.exec_cmd("my-scratch " .. args)) end,
      desc = "open a scratch buffer",
      args = { { hint = "buffer name", values = { { "notes", "daily notes" } } } },
    },
  },
})
```

Each `args` entry is one argument position. `Enter` waits until every position before the first `optional = true` one is typed and shows the command's usage, here `<BUFFER_NAME>`, built from the hints; end `desc` with your own, e.g. `"open a scratch buffer <NAME>"`, to replace it.

Install [fzf](https://github.com/junegunn/fzf) to get a searchable completion menu in the command bar instead of plain cycling.

### Other Extensions

You can also reference HyprVim submaps in your own keybinds after sourcing HyprVim.

If you make an enhancement that you think would benefit the community then please submit a pull request and I'll be happy to review it.

## 💬 Community

Questions, ideas, or want to show off your config? Join the [HyprVim Discord](https://discord.gg/Kr5JrhVR8R).

Bug reports and feature requests still belong in [GitHub issues](https://github.com/uhs-robert/hyprvim/issues) so they don't get lost in chat.

## 💖 Sponsor

HyprVim is free and stays free. I build it in my spare time. If it saves you time, [sponsor me on GitHub](https://github.com/sponsors/uhs-robert).

<a href="https://github.com/sponsors/uhs-robert"><img alt="Sponsor on GitHub Sponsors" src="https://img.shields.io/badge/GitHub%20Sponsors-Sponsor-6DDFA0?style=for-the-badge&labelColor=192330&logo=githubsponsors&logoColor=white" /></a>
