# HyprVim Release Notes

## Unreleased

### New Features

- **Surround** ([#72](https://github.com/uhs-robert/hyprvim/issues/72)): put text in brackets, quotes, tags or function calls by the rules of the vim-surround plugin. `S` in VISUAL takes the selection, and in line-wise visual mode the delimiters get lines of their own. In NORMAL `ys` takes `w`, `e`, `$`, `iw` or `aw`, and `yss` takes the line. Other motions after `ys` are left out. `gs` is a shortcut for the word or the selection, which differs from Vim, where it sleeps. `(` adds spaces inside and `)` does not, `t` asks for a tag, and `f` asks for a function name. One undo takes it back, and your clipboard and registers stay as they were. After text over several lines the cursor is behind the closing delimiter, and formatting such as bold is lost in the text that is surrounded. The [guide](docs/guide/04_Advanced.md#-surround) lists the keys and the differences from the plugin.
- **`gh` lists your keys** ([#71](https://github.com/uhs-robert/hyprvim/issues/71)): `gh` in NORMAL, or `:help keys`, opens a list of the keys that are bound, grouped by mode, with your own `keymaps` that have a `desc`. In Vim `gh` starts Select mode, which HyprVim does not have. To fill the list, more binds now have a description, so the which-key HUD shows a few more rows, such as `SPACE` in NORMAL and the arrow keys in NAVIGATE. It also names `"`, `~` and `\` correctly. See the [Basics guide](docs/guide/02_Basics.md#-the-key-list).
- **`gn` and `gi` open the editor from NORMAL** ([#70](https://github.com/uhs-robert/hyprvim/issues/70)): they already did in visual mode. This differs from Vim in NORMAL and VISUAL, where `gn` selects the next search match, and `gi` inserts where INSERT mode was last left. The [guide](docs/guide/04_Advanced.md#%EF%B8%8F-edit-text-in-vimnvim) has the details.
- **Navigate mode for file explorers, menus and dropdowns** ([#38](https://github.com/uhs-robert/hyprvim/issues/38)): `SUPER+V` in Thunar, Nautilus, Nemo, Dolphin or PCManFM-Qt now enters NAVIGATE, where `j` and `k` move, `l` opens, `h` goes to the parent folder, `SPACE` selects items one by one, `y`, `x` and `p` copy, cut and paste files, `d` moves them to the trash, `r` renames and `/` searches. NORMAL is made for text, and its `dd` cut every file in the folder. `SUPER+SHIFT+V` enters NAVIGATE in any app, where `h`, `l` and `SPACE` are the plain keys for menus and dialogs, and the mode follows the focus between text apps and file explorers. That chord is newly taken by default: if you bind it yourself, set `keys.navigate` to another key, or to `false` for no bind. HyprVim leaves it alone when your `activate` or `exit` key is `SHIFT + V`. If you set your own `which_key.auto_show.disabled`, it replaces the default list, so add `"NAVIGATE"`, `"NAV-VISUAL"` and `"NAV-SELECT"` to keep the HUD from opening in them. See the [Modes guide](docs/guide/03_Modes.md#-navigate-mode).
- **Per-app setting** ([#38](https://github.com/uhs-robert/hyprvim/issues/38)): `apps` maps a window class to `"off"`, where HyprVim never takes a key, or to `{ mode = "navigate" }` or `{ mode = "normal" }`, the mode that suits the app. If you use DesertFox in Firefox, or DesertBird in Thunderbird or Betterbird, set those apps to `off` so the extension gets its keys. See the [Configuration guide](docs/guide/01_Configuration.md#apps).
- **Start NAVIGATE with the focus**: `apps = { thunar = { mode = "navigate", start = "focus" } }` turns NAVIGATE on when a window of the app gets the focus and off when the focus moves on. After you exit it by hand it stays off until you have been in another app. Text fields and dialogs of the app need `i` first unless `auto_insert` is on, and only binds with `submap_universal` work while a mode is on. See the [Modes guide](docs/guide/03_Modes.md#starting-navigate-with-the-focus).
- **INSERT and NORMAL in text fields**: with `auto_insert = true`, a text field that gets the focus in NAVIGATE, such as Thunar's path bar or a rename dialog, switches to INSERT, and NAVIGATE comes back when you leave it. `ESC` in such a field gives NORMAL, so you edit a path or a name with Vim's keys, and a second `ESC` goes to the app, so a dialog takes two presses to close. In the fields of a file explorer `u`, `o`, `O`, `j`, `k` and the search keys such as `/` do nothing and a click cancels a pending operator, because those keys would reach the files or rename one. `SUPER+V` enters NORMAL there. It is off by default, needs Hyprland 0.57 or newer and cannot run together with fcitx or ibus. A git install compiles a small helper, which needs a C compiler. It is a best effort: right-click menus over a field, Chromium's save dialog and probably XWayland apps are not reported, Calc's grid always counts as a field, and a report can come up to about 0.3 seconds late, so an edit typed right after you leave a field can still reach the files. File managers other than Thunar are untested. See the [Modes guide](docs/guide/03_Modes.md#insert-and-normal-in-text-fields).
- **Custom close handler** ([#32](https://github.com/uhs-robert/hyprvim/issues/32)): set `close_handler` to a custom function to take over the window closes that HyprVim performs for `:q`, `:q!`, `:wq`, `:qa`, `:qa!`, and `:only`. The handler receives target window addresses and a kill flag and is responsible for closing them; the default is nil, which uses HyprVim's own close behavior.
- **Last window and quick set/delete in the jump menu** ([#30](https://github.com/uhs-robert/hyprvim/issues/30)): `''` or ``` `` ``` jumps to the last focused window from Hyprland's focus history, like Vim. The jump menu also takes `=` to set a mark and `-` to delete one, so a single bind covers all three.
- **WhichKey on Quickshell** ([#25](https://github.com/uhs-robert/hyprvim/issues/25)): set `which_key.frontend = "quickshell"` and the HUD is drawn by your running [Quickshell](https://quickshell.org) config instead of eww, so it can match the rest of your shell. HyprVim resolves the same items as before, writes them to a JSON file and calls the `hyprvim_whichkey` IPC target; `which_key.quickshell_ipc` points it at a specific instance. The protocol is in the [WhichKey guide](docs/guide/05_WhichKey.md#-quickshell-frontend), and [extras/quickshell](extras/quickshell) has a plain reference component. eww stays the default.
- **Prompt bar on Quickshell** ([#27](https://github.com/uhs-robert/hyprvim/issues/27)): set `prompt.frontend = "quickshell"` and the `:`, find and replace prompts open in your Quickshell config instead of a terminal, with the same completions, argument candidates and history. `:!cmd` output shows in the bar too. HyprVim writes a JSON spec, calls the `hyprvim_prompt` IPC target through `which_key.quickshell_ipc`, and gets the line back through the same callback the terminal uses, so both share one history file; with no instance answering, the terminal bar opens as before. The protocol is in the [Modes guide](docs/guide/03_Modes.md#-quickshell-prompt), and [extras/quickshell](extras/quickshell) has a plain reference component.
- **`d`, `c` and `y` up to a character** ([#61](https://github.com/uhs-robert/hyprvim/issues/61)): `dfx`, `ct(`, `yFx` and the same with `;` and `,` now work on the current line, with a count and a register. A letter typed within about 0.07 seconds of the character in `cfx` is lost. On a busy machine or with a far target that can also happen to a letter typed a little later. The [guide](docs/guide/02_Basics.md#delete-change-and-yank-up-to-a-character) lists the differences from Vim.
- **Small-delete register `"-`** ([#64](https://github.com/uhs-robert/hyprvim/issues/64)): text that you delete or change within a line, as with `x`, `dw` or `dfx`, now goes to `"-` as in Vim, and no longer to `"1`. `"1` to `"9` keep only whole lines and text with a line break, so a line from `dd` stays there while you delete words. To paste the last small delete by name, type `"-p` instead of `"1p`; a plain `p` works as before. A whole-line delete into a named register, such as `"add`, now also goes to `"1`. The [guide](docs/guide/04_Advanced.md#special-registers) has the details.
- **`p` over a selection saves the replaced text** ([#64](https://github.com/uhs-robert/hyprvim/issues/64)): `p` in VISUAL and line-wise visual mode puts the text it replaces in `""` and in `"-` or `"1`, as in Vim, so the next `p` pastes it. It used to be lost. `P` pastes without a change to the registers, now also in line-wise visual mode. Both take a count, and an empty register or `"_` deletes the selection. Keys typed within about 0.07 seconds of the `p` are ignored. The [guide](docs/guide/03_Modes.md#in-visual-mode) lists the differences from Vim.
- **Commands say what they need**: `Enter` on a command still missing a required argument keeps the line and shows its usage, e.g. `opacity needs: <A [I] [F] | reset [WINDOW]>`, instead of running and failing. The completion menu shows each command's usage between its name and description when there is room. Argument specs take `optional = true`, including in your own `commands`, and the Quickshell prompt spec carries `min_args` and `usage` per completion and `optional` per argument, see the [Modes guide](docs/guide/03_Modes.md#spec).
- **`:silent !cmd`** launches a shell command detached without showing its output, and Tab after `:silent !` completes command names like `:!` does.

### Bug Fixes

- **An unknown key cancels the command, as in Vim** ([#83](https://github.com/uhs-robert/hyprvim/issues/83)): after `d`, `g`, `r`, `"` and the other keys that wait for another one, a key with no meaning there did nothing and the command kept waiting. It now cancels the command and drops its count and register, and so do `ESC`, `BACKSPACE` back to a mode, and the letter of a mark that is not set. After `` ` `` all of these now stay in NORMAL, where `ESC` used to turn HyprVim off: only a jump does. In VISUAL, `ESC` or an unknown key after `i`, `a` or `g` keeps the selection, where `ESC` after `i` or `a` used to go to NORMAL. A cancelled `g` no longer makes `I` start a line too high. Commands that HyprVim does not have, such as `dj` and `ci"`, cancel too. Your own [`keymaps`](docs/guide/01_Configuration.md#keymaps) in these menus work as before, and now replace a built-in key in other spellings too. The [guide](docs/guide/02_Basics.md#-cancelling-a-command) has the details and the differences from Vim.
- **`gG`, `dgG`, `cgG` and `ygG` are gone** ([#83](https://github.com/uhs-robert/hyprvim/issues/83)): Vim has no such commands, and `gG` is gone in the visual modes too. Use `G`, `dG`, `cG` and `yG`. In `keymaps` you can still bind `SHIFT + g` in these menus.
- **INSERT stays on when `gg`, `gt` and some other keys overlap the next one** ([#83](https://github.com/uhs-robert/hyprvim/issues/83)): in NORMAL, with the last key of `gg`, `gt` or `gT` still down when you typed `i`, INSERT ended when that key came up, and the letters ran as commands. The same happened after `CTRL+X`, `CTRL+P` and `CTRL+V` in the visual modes, after `D` there in a terminal, and after `gg` in NAVIGATE. After `a`, `A` or `I` a quick `ESC` went back to INSERT.
- **`I` and `A` insert on a selection** ([#82](https://github.com/uhs-robert/hyprvim/issues/82)): in VISUAL they opened the menus of `i` and `a`, and in line-wise visual mode they did nothing. `I` now inserts at the start of the first selected line and `A` after the selection, in line-wise visual mode at the end of the last line. In LibreOffice Writer both can land a character or a line off. The [guide](docs/guide/03_Modes.md#in-visual-mode) lists the other differences from Vim.
- **Fast typing in line-wise visual mode keeps the right lines and mode** ([#82](https://github.com/uhs-robert/hyprvim/issues/82)): with a motion right behind `V`, as in a fast `Vjd`, only the line that the motion went to was selected. With overlapping keys, as in `VGc`, line-wise visual mode could come back after the change, and the letters typed next ran as commands.
- **A count works on text objects in VISUAL**: `v2iw` selected only the word behind the two, and now selects both. The same goes for `aw`, `ip` and `ap`.
- **`5gg`, `5G` and `5ge` use their count** ([#82](https://github.com/uhs-robert/hyprvim/issues/82)): in NORMAL and VISUAL, `gg` and `G` ignored a count and went to the start or end of the document, and `ge` moved one word. They now go to that row, counted on screen up to 1000, or back that many words. A terminal ignores the count on `gg` and `G`. The [guide](docs/guide/02_Basics.md#-counts) has the details.
- **A count before `gg` or `G` cancels an operator instead of reaching the start or end of the document** ([#82](https://github.com/uhs-robert/hyprvim/issues/82)): `d5gg`, `c5G` and the like dropped the count and acted up to the start or end of the document. They now cancel, and so does a count before `gg` or `G` in line-wise visual mode. This differs from Vim, which goes to that line. The [guide](docs/guide/02_Basics.md#-counts) has the details. `cE` now works, and `ESC` in the `g` menu of line-wise visual mode stays in that mode.
- **Terminals are recognized by their program** ([#70](https://github.com/uhs-robert/hyprvim/issues/70)): a terminal with a window class of its own, such as `kitty --class my-monitor`, was treated as a text app, so the editor keys, `p`, `P`, `D` and `X` sent it `CTRL+C` and interrupted the program in it. `y` still does. Known terminal programs now always count, and get raw Vim keys for motions as other terminals do. `terminal_classes` still replaces the list of classes, but leaving a class out no longer excludes a known terminal. See the [Configuration guide](docs/guide/01_Configuration.md#terminal_classes).
- **The editor no longer loads an old selection** ([#70](https://github.com/uhs-robert/hyprvim/issues/70)): with nothing selected, `SUPER+N` and `SUPER+I` could open text selected earlier, also in another window, and saving pasted it a second time. The editor now opens empty, also in editors that copy the current line on `CTRL+C`, and saving pastes at the cursor. An image on the clipboard stays there, and the text goes back to the window it came from.
- **`D` and `X` in VISUAL delete whole lines** ([#64](https://github.com/uhs-robert/hyprvim/issues/64)): `D` deleted the text before the selection and kept the selected text, and saved it in no register. `X` deleted only the selection. Both now delete every line that the selection touches, as in Vim, and the text goes to `"1` or the register you name. In line-wise visual mode `D` does what `d` does. The [guide](docs/guide/03_Modes.md#in-visual-mode) lists the differences from Vim.
- **A config reload turns HyprVim off**: a mode that was on stayed on, but HyprVim no longer knew about it, so NORMAL or NAVIGATE could stay on when the focus moved to an app set to `off`.
- **Launchers and popups get their keys** ([#41](https://github.com/uhs-robert/hyprvim/issues/41)): with a mode on, typing in a launcher such as rofi ran as commands in the window behind it, so `d` in NAVIGATE could trash a file. HyprVim now steps aside while a launcher or popup has the keyboard and brings the mode back afterwards. This needs Hyprland 0.57 or newer. For popups that share the keyboard with the window it is a guess, which can be wrong in a few cases, see the [Modes guide](docs/guide/03_Modes.md#-launchers-and-popups).
- **One Escape in NORMAL is one Escape in the app**: the app got it twice, so a single press closed a submenu together with its parent menu.
- **Exiting HyprVim keeps copied files**: entering and leaving NORMAL replaced files on the clipboard with their paths as text, so they could no longer be pasted in a file explorer.
- **Ghostty, Alacritty, footclient and xterm count as terminals**: the built-in list had names that Ghostty and Alacritty windows never have, and lacked the other two, so NORMAL sent them GUI shortcuts for motions instead of raw Vim keys.
- **A mark jump runs once** ([#39](https://github.com/uhs-robert/hyprvim/issues/39)): from the second jump in a session, the jump ran again for each earlier one and dropped you out of vim mode. Deleting a mark had the same problem.
- **`ddp`, `yyp` and `xp` work at typing speed** ([#54](https://github.com/uhs-robert/hyprvim/issues/54)): after `d` or `y` with a motion, the mode stayed on for about 0.3 seconds, so a `p` typed right away did nothing and a quick `dddd` deleted three lines. `xp` pasted older text. The mode now ends with the cut or copy, and `p` pastes the text just taken. A motion typed right after `p` now acts after the paste. The paste used to wait 0.15 seconds, so the motion went first.
- **Counts work with `d`, `c` and `y`** ([#50](https://github.com/uhs-robert/hyprvim/issues/50)): `2dd`, `4yy` and `2cc` acted on one line, a count after the operator as in `d3w` was ignored, and the unused count repeated the next motion. The count now works before the operator, after it or in both places. The [Basics guide](docs/guide/02_Basics.md#-counts) lists the differences from Vim.
- **`f`, `F`, `t` and `T` stay on the line** ([#55](https://github.com/uhs-robert/hyprvim/issues/55)): they opened a prompt and searched the whole document through the app's find bar. They now take one character without a prompt, move to it within the current line, also with a count, and leave the cursor in place when it is not there. `;` and `,` repeat them and no longer repeat a `/` search. They also work in the text fields of a file explorer. The [guide](docs/guide/02_Basics.md#on-the-line) lists the differences from Vim.

## [v4.0.1](https://github.com/uhs-robert/hyprvim/releases/tag/v4.0.1) - 2026-09-22

### Bug Fixes

- **Hyprland 0.57: clean exits and working mouse in vim mode**: on Hyprland 0.57, the `SUPER+V` and `SUPER+Escape` exits let their key-down reach the focused app, and did nothing at all when `SUPER` was let go first. In one-shot submaps `BackSpace` reached the app too. These now run on key-down on 0.57 and keep running on key-up on older Hyprland. Mouse clicks and the scroll wheel also work again in modes that swallow unbound keys, such as NORMAL and VISUAL.

- **Escape and BackSpace reach your apps when WhichKey is closed**: with WhichKey enabled, `Escape` and `BackSpace` outside vim mode closed the HUD and also reached the focused app, even while the HUD was open. They now close an open HUD and stop there, and pass through untouched when it is hidden.

- **HyprVim no longer hijacks your config's modules** ([#23](https://github.com/uhs-robert/hyprvim/issues/23)): internal modules used generic names like `config` and `lib.utils`, and loading HyprVim evicted and replaced the user's own modules of the same name, so a later `require("config")` in a keybind callback got HyprVim's. Internals now live under `hyprvim.*`, resolved from the install directory without touching `package.path` ([#24](https://github.com/uhs-robert/hyprvim/pull/24)).

> [!NOTE] Only code that required HyprVim internals by their bare names, like `require("vim")`, is affected; use `require("hyprvim.vim")` instead. `require("hyprvim").setup(...)` is unchanged.

## [v4.0.0](https://github.com/uhs-robert/hyprvim/releases/tag/v4.0.0) - 2026-09-21

### Breaking Changes

**`:move` is pixels only.** `:move X Y` nudges the window; send it to a workspace with `:move_workspace N` (was `:move N`). `:move 5` now says what it expected instead of guessing.

**Removed commands.** `:term` is now `:terminal` (or `:t`), `:tab N` is `:workspace N` (or `:ws N`), and `:exit` is gone since `Escape` dismisses the bar.

**Session commands ask first.** `:shutdown`, `:reboot` and `:logout` confirm with `y/N` in the bar. Add a bang, e.g. `:shutdown!`, to skip the question.

**Renamed, old names still work.** Commands now read as families, and every previous name below resolves as an alias:

| Now | Was |
| --- | --- |
| `:window` | `:focus` |
| `:move_workspace`, `:move_workspace!` | `:move_to_workspace`, `:move!` |
| `:move_monitor`, `:move_special` | `:send_monitor`, `:send_special` |
| `:workspace_next`, `:workspace_prev` | `:tabn`, `:tabp` |
| `:resize_width`, `:resize_height`, `:size` | `:resize`, `:vresize`, `:resize_exact` |
| `:opacity_active`, `:opacity_inactive`, `:opacity_fullscreen` | `:active_opacity`, `:inactive_opacity`, `:fullscreen_opacity` |
| `:edit` | `:e` |

### New Features

- **Tab completion.** With [fzf](https://github.com/junegunn/fzf) installed, `Tab` opens a searchable menu of every command and what it does; search matches descriptions too, so `close` finds `:q` and `:only`. A second `Tab` completes arguments: open windows by class and title, workspaces, monitors, layouts, and for `:set` every Hyprland option plus its current value, default and range. Without fzf, `Tab` cycles matches as before.
- **History.** `Up` recalls earlier commands, kept per prompt under `$XDG_STATE_HOME/hyprvim/history` with private permissions. Typos are not recorded.
- **Chaining.** `:float on | center | opacity 0.9` runs several commands in order and stops at the first that fails.
- **Relative values.** `:opacity -0.1`, `:opacity_active +0.05` and `:gaps +2` adjust from the current value.
- **Target any window.** A trailing selector acts on another window without focusing it: `:opacity 0.8 address:0x1234`, `:tag +work class:firefox`.
- **Any Hyprland option.** `:set OPTION VALUE` reaches every setting, and `:layout` switches between dwindle, master, scrolling and monocle.
- **Layout commands.** `:layoutcmd` runs the commands your layout provides, listing only the ones the active layout answers.
- **New commands.** Groups (`:group`, `:group_next`, `:group_prev`, `:group_window N`, `:group_move`, `:group_lock`), `:next` and `:prev`, `:workspace_monitor`, `:workspace_swap`, `:tag`, `:untag`, `:swallow`, `:renderer_reload`, `:submap` (your own submaps included), `:marks`, `:reboot`, `:help COMMAND`, and `:3` to focus workspace 3.
- **Clearer errors.** Commands check their arguments and say what they expected, and an unknown command suggests the nearest one.
- **Richer user commands.** `commands` entries in `setup()` can be a table with a description and argument completions, so your own commands sit in the menu alongside the built-in ones.
- **Nix support.** A flake and Home Manager module, thanks to [@Battguy](https://github.com/Battguy) in [#7](https://github.com/uhs-robert/hyprvim/pull/7).

New options under `prompt`: `completion_menu`, `completion_height`, `history` and `history_size`.

### Bug Fixes

- **Prompt bar restores its size** when another window takes focus while the completion menu is open.
- **`:reload` and `:logout!` no longer block the compositor.** Both shelled out synchronously on Hyprland's thread.

### Internal

- `docs/command-help.md` and `:help` are generated from the command tables, and `scripts/check-commands` keeps them consistent, so the reference can no longer drift from what the commands do.

## [v3.0.0](https://github.com/uhs-robert/hyprvim/releases/tag/v3.0.0) - 2026-09-17

### Breaking Changes

**Default activation chord is now `SUPER + V`, exit is `SUPER + ESCAPE`**

The old `SUPER + ESCAPE` / `SUPER + SHIFT + ESCAPE` pair had no mnemonic plus the exit chord was a bit long/complex. You know it's bad when you're the creator and not even you use the default config! `V` is easy to remember, it stands for Vim mode.

> [!NOTE] Some setups may already bind `SUPER + V` to clipboard history; if yours does, then set `keys.activate` to another free key.

## [v2.1.0](https://github.com/uhs-robert/hyprvim/releases/tag/v2.1.0) - 2026-09-14

### New Features

- **Diagonal cursor movement**: chord binds (for example `H+K`) move the cursor omni-directionally across every speed tier, in addition to the cardinal `H`/`J`/`K`/`L` axes. Both key orderings are bound, since Hyprland chords are order-sensitive.
- **QuickClick submap**: `LEADER+;` gives one-shot label-jump clicking without entering the full Cursor submap. Cursor mode also gains reordered click mappings and right-click variants for `wl-kbptr`.
- **Submap groups sorted into their own section**: nested submaps now sort to the bottom of the which-key list by name instead of being interleaved with plain bindings.
- **Submap exit keys hidden from the list**: `ESC` and `BS` already appear in the HUD footer, so the per-submap exit rows are gone.
- **Configurable row density**: new `$row_padding_y` in `theme.conf` tunes the vertical padding on each key row.

### Bug Fixes

- **Temp files stay private**: clipboard reads, register previews and prompt input used `os.tmpname`, leaving mode-0644 files in `/tmp` holding whatever you copied or typed, under a name any local user could predict. They now live under `$XDG_RUNTIME_DIR/hyprvim/tmp` (0700).
- **Center layouts scale to the item count**: a six-item submap no longer renders as four near-empty columns; the column count follows how many rows actually fit the monitor.
- **Overflow stays on the configured edge**: a long list on a top-anchored HUD no longer flips to bottom-center.
- **Vertical layout kept on more monitors**: panel height was overestimated and rotated monitors reported their unrotated height, so the column fallback fired on screens where the list fit fine. Chrome and row height now come from the measured widget.
- **`BackSpace` labels normalized to `BS`**: non-exit bindings on that key rendered the raw Hyprland name.

### Internal

- Dead which-key panel-width plumbing removed, along with a file handle leaked on every submap change.

## [v2.0.1](https://github.com/uhs-robert/hyprvim/releases/tag/v2.0.1) - 2026-06-16

### Bug Fixes

- **Replace and open-editor no longer break later keystrokes**: `r`/`R` replace and `vim-open-editor` used `wtype`, which swapped Hyprland's active keymap and left subsequent native `send_shortcut` injections (the delete/change cut, paste) silently dropped until reset. Both now use Hyprland's native `send_shortcut` for all key emulation.
- **Updater skips redundant stable updates**: the auto-updater no longer re-fetches and checks out when HEAD is already at or past the latest release tag.

### Removed

- **`wtype` dependency**: no longer required; all keybind emulation now runs through native `send_shortcut`.
- **`input_method` config option**: replace always uses native injection with clipboard paste.

## [v2.0.0](https://github.com/uhs-robert/hyprvim/releases/tag/v2.0.0) - 2026-06-13

### Breaking Changes

- **Lua rewrite for Hyprland 0.55+**: HyprVim is now a modular Lua plugin for Hyprland's new Lua config format. Your config must be migrated to Lua. Legacy `.conf` users should stay on the [`legacy-conf`](https://github.com/uhs-robert/hyprvim/tree/legacy-conf) branch.
- **Install path moved to XDG data dir**: HyprVim now installs to `$XDG_DATA_HOME` instead of the config dir.
- **User theme/config moved to `$XDG_CONFIG_HOME`**: Custom themes and overrides now live under the XDG config directory.

### New Features

- **Auto-updater**: New update checker with `stable`, `nightly`, and `pinned` channels, plus handling for package-managed and detached nightly installs.
- **User-defined commands**: Define your own `:` commands via config. Adds 10+ built-in commands (opacity/dim via `set_prop`, resize, size, gaps, tab, move-pixel, and more) with string workspace selectors. In NORMAL mode, type `:help` to see them all.
- **Command completion cycling**: Repeated `Tab` cycles through completions in the command/prompt bar.
- **User keybind overrides**: New `keymaps` config lets you override submap binds.
- **Public API from `setup()`**: `setup()` now exposes a public API for programmatic use.
- **`*` register and live previews**: Adds the `*` selection register, live register-content previews in the which-key HUD, fallback register labels, numbered-register cycling on yank, and count multipliers for paste.
- **Clipboard persistence**: The system clipboard is now preserved across vim-mode sessions.
- **Configurable replace input**: Non-blocking replace prompts with a configurable input method.
- **Editor returns to submap**: `vim-open-editor` returns to the originating submap on exit.
- **Per-submap which-key timing**: Per-submap `delay_ms` and a global `vim_delay_ms`, with instant HUD display and a slide animation for the which-key layer.
- **New extras**: Tridactyl config and docs; Thunderbird `tbkeys` gains count and visual-mode support. The `wl-kbptr` extra has been removed.

### Improvements

- Bash scripts replaced by Lua modules throughout (window rules, terminal-class detection, theme apply, editor I/O, updater).
- Terminal-based prompt bar replaces the external menu tool; prompts and clipboard I/O migrated to async APIs supporting concurrent prompts.
- Declarative `Submap.define` API with a submap registry and aliases; submap transitions routed through a central Submap API.
- Custom terminal flags and user tables are deep-merged.
- Documentation moved from the GitHub wiki into the repo under `docs/guide` (allowing guides to be version controlled).

### Performance

- **In-process dispatch**: Logic runs natively in Hyprland's Lua runtime instead of spawning a shell (and often `jq`/`hyprctl`) per keystroke, cutting latency across motions, operators, and submap transitions.
- **Leaner which-key HUD**: Register items are built without `jq`, monitor geometry is passed straight to the renderer, redundant shell cleanup calls are removed, and hidden-HUD closes are skipped.
- **Fewer shell round-trips**: Find batches state-file access and the visual-line setup shell call is dropped.
