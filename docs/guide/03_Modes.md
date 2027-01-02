HyprVim includes many modes from Vim. The goal is for your muscle memory from Vim to carry over seamlessly.

Some Hyprland and desktop-specific conveniences were added for a better experience and to handle edge cases.

## 👁️ Visual Mode

### Entering VISUAL from NORMAL

| Key       | Description                 |
| --------- | --------------------------- |
| `V`       | Enter visual mode           |
| `SHIFT+V` | Enter line-wise visual mode |

### In VISUAL Mode

- Use navigation keys (`h`, `j`, `k`, `l`, `w`, `b`, etc.) to extend selection
- Press `y` to yank selection
- Press `d` to delete selection
- Press `D` or `X` to delete every line that the selection touches
- Press `c` to change selection (delete and enter insert)
- Press `I` to insert at the start of the first selected line, or `A` to insert after the selection. In line-wise visual mode `A` inserts at the end of the last selected line
- Press `p` to paste over the selection and save the replaced text, or `P` to paste and keep the registers as they are. Both take a count and also work in line-wise visual mode
- Press `S` or `gs` and then a bracket, a quote, `t` for a tag or `f` for a function call to put the selection between delimiters. In line-wise visual mode they get lines of their own
- Press `g` to access G-VISUAL for go commands (`ge`, `gg`, `gs`, `gn`, and `gi`). `gg`, `ge` and `G` take a [count](02_Basics.md#-counts)
- Press `i` or `a` and then `w` or `p` to select a word or a paragraph. `ESC` or an unknown key after `i`, `a` or `g` [cancels](02_Basics.md#-cancelling-a-command) that command and keeps VISUAL and the selection
- Press `ESC` to return to NORMAL mode

> [!NOTE]
> `gn` and `gi` send the selected text to Vim/Nvim for editing in NORMAL or INSERT mode, respectively, and return to NORMAL. They work the same in line-wise visual mode. This differs from Vim, where `gn` extends the selection to the next search match. See [Edit Text in Vim/Nvim](04_Advanced.md#%EF%B8%8F-edit-text-in-vimnvim).

> [!NOTE]
> `S` works as in the vim-surround plugin. Without the plugin Vim's `S` changes the lines. `gs` is HyprVim's own shortcut for `S`, and neither Vim nor the plugin has it in VISUAL. See [Surround](04_Advanced.md#-surround) for the delimiters and the differences from the plugin.

Differences from Vim for `I` and `A`:

- On a selection made backward, `I` still goes to the start of the first selected line and `A` to the end of the selection. Vim mostly follows the cursor
- In line-wise visual mode `A` always appends at the end of the last line. Vim appends after the column of the cursor
- `v3I`, `v3A`, `V3I` and `V3A` insert the text once. Vim inserts it three times
- `vA` with the cursor at the end of a line or on an empty line starts on the next line, as `a` does in NORMAL. `vI` on an empty first line also starts on the next line
- If the motions leave nothing selected on an empty line, as with `vjk`, `I` can start a line up and `A` a line down. The same goes for motions that cannot move: up from an empty first line, or down from an empty last line
- On wrapped text `I` goes to the start of the screen row, not of the whole line
- On wrapped text in a browser, after `V`, `k`, `j`, which selects up a row and back down, both can be one row off
- In Firefox both can start on the line above when the selection begins or ends on an empty line ([#66](https://github.com/uhs-robert/hyprvim/issues/66))
- In LibreOffice Writer both can land a character or a line off, because its arrow keys do not collapse a selection to its edge. A letter typed right behind `I` or `A` can replace the selection there
- On a busy machine, `I` or `A` typed within about 30 ms of a motion or command can act before it. The motion or command is then dropped, so a fast `v5jA` inserts behind the old cursor position, and a fast `VdI` deletes nothing
- After you select several lines with the mouse, `I` and line-wise `A` can go to the row of the cursor instead of the first or last selected row, as with `vVI`, `vVA`, `vkI` and `v$I`

`D` and `X` put the lines in the registers like `dd`. Differences from vim:

- The lines go, but one empty line can stay, as after `d` in line-wise visual mode
- A line that the selection reaches only at its very start stays. After `vj` from the start of a line, `D` deletes one line and Vim two. If only a line break is selected, nothing happens
- `vD` without a motion does nothing, because nothing is selected yet. Vim deletes the line. Some editors copy the line then, so `D` also does nothing where the two cases look the same: with the last character of a line and its break selected, or all of a line of one or two characters
- A line is a row on screen, so on wrapped text it deletes rows. If the selection reaches over several rows of one line, nothing is deleted
- In VISUAL HyprVim copies the selection to count its lines, selects the lines and copies them to check that they are the right ones. If they are not, or the app does not hand over a copy within 0.3 seconds, nothing is deleted. That is also so for several paragraphs in a rich-text field that copies a blank line between them
- Keys typed in that time are ignored. That is about 0.08 seconds for text within a line, 0.11 seconds for several lines and 0.14 to 0.18 seconds with `"_`, longer for a hundred lines, right after a long delete such as `60x`, or on a busy machine. `ESC` in that time cancels the delete
- If several lines are selected and the selection has Hebrew, Arabic or a related script in it, nothing is deleted
- In a terminal they send other keys, which the program in it handles its own way

`p` over a selection puts the replaced text in `""` and in `"-`, or in `"1` for whole lines and several lines. So a second `p` over a selection pastes what the first one removed. A register is typed before `v`, as in `"avep`, and is only where the text comes from. `"` does nothing in VISUAL. If the register is empty, or `"_`, the selection is deleted, and `p` saves it. One undo takes the paste back. Differences from Vim:

- Keys typed while `p` works are ignored. That is about 0.06 to 0.07 seconds, longer on a busy machine or right after a long delete such as `60x`, and about 0.36 seconds when nothing is selected or the app gives no text, as in a password field. A `p` or `P` typed within 0.2 seconds of the paste waits until that time is over, and keys typed after it are ignored until then. `ESC` before the paste cancels it
- `vp` without a motion pastes at the cursor and saves nothing, because nothing is selected yet. Vim replaces the character under the cursor. Some editors copy the line then. HyprVim does not save that, except on a line of one character and in rare cases on a line with Hebrew or Arabic
- A selected line break without other text is replaced but not saved
- If the app does not hand over the whole text within 0.3 seconds, nothing changes. If it gives none at all, as in a password field, the text is pasted and nothing is saved. That can also happen to a large selection that an app copies too slowly, such as 1 MB in a Qt app, and one undo brings it back. In both cases `p` with an empty register or `"_` changes nothing
- The clipboard keeps the pasted text, with a count all copies of it, while `""` has the replaced text. So `CTRL+V` in INSERT or in another window pastes the same text again, and `p` the replaced one
- After the paste the cursor is behind the pasted text. In Vim it is on the last character, or at the start of a pasted line
- Lines go in as they are in the register. `dd` saves a line without its break, so `V3p` puts three copies on one line, and a line pasted over a word does not get a line of its own
- `"*p` pastes the selection over itself in most apps, because selected text is what `"*` holds
- With text on the clipboard that is not HyprVim's own, `ESC` in that time puts back text and images, but copied files only as their paths
- In a terminal `p` and `P` only send the paste key, so no text is saved

## ✏️ Insert Mode

### Entering INSERT from NORMAL

| Key            | Description                   |
| -------------- | ----------------------------- |
| `I`            | Insert before cursor          |
| `A`            | Insert after cursor           |
| `SHIFT+A`      | Insert at line end            |
| `SHIFT+I`      | Insert at line start          |
| `O`            | Open line below               |
| `SHIFT+O`      | Open line above               |
| `CTRL+O`       | Open line below (Shift+Enter) |
| `CTRL SHIFT+O` | Open line above (Shift+Enter) |

> [!TIP]
> In a chat app? Use [CTRL+O] to append a new line without sending your message.

### In INSERT Mode

- All keys will pass through except for `ESC`. You may type normally, just like in Vim.
- Keep in mind, a submap is still active while in INSERT mode. So, only your `submap_universal` keys from Hyprland will work while in a submap.
- Press `ESC` to return to NORMAL mode, or to NAVIGATE mode if you came from there. With [`auto_insert`](#insert-and-normal-in-text-fields), `ESC` in a text field always gives NORMAL.

> [!NOTE]
> [Learn more about bind flags here](https://wiki.hypr.land/Configuring/Basics/Binds/#bind-flags) to make keybinds global to all submaps.

## 📁 Navigate Mode

NAVIGATE is for file explorers, menus and dropdowns. It has its own keys, because NORMAL is made for text and its editing keys would act on every file in the folder.

### Entering NAVIGATE

- `SUPER + V` enters it in Thunar, Nautilus, Nemo, Dolphin and PCManFM-Qt, and in any app you [set to `navigate`](01_Configuration.md#apps). With [`auto_insert`](#insert-and-normal-in-text-fields) it enters NORMAL there while a text field has the focus
- `SUPER + SHIFT + V` enters it in any app, also from NORMAL. Use it for menus, dropdowns and file dialogs, which HyprVim cannot detect

The mode follows the focus. Move from a text app to a file explorer and NORMAL becomes NAVIGATE, or INSERT if `auto_insert` finds a text field with the focus there; move back and it becomes NORMAL again. A NAVIGATE you entered by hand stays between text apps, and INSERT always stays INSERT.

### Starting NAVIGATE with the focus

An app set to [`start = "focus"`](01_Configuration.md#apps) starts NAVIGATE by itself when one of its windows gets the focus:

```lua
require("lua/plugins/hyprvim").setup({
  apps = { thunar = { mode = "navigate", start = "focus" } },
})
```

- HyprVim turns off again, also from INSERT, when the focus moves to an app without the setting or to an empty workspace. A mode you started with a shortcut follows the focus as described above instead
- After you exit with `SUPER + V`, it stays off in the app's dialogs and other windows. It starts again once another app, or an empty workspace, had the focus in between. Launchers and popups do not count
- If you get to the app from a submap of your own, such as one for moving between windows, NAVIGATE starts when that submap ends
- Text fields and dialogs of the app start in NAVIGATE too, because HyprVim cannot tell that you are about to type. Press `i` first, or a name typed in the path bar runs as commands. [`auto_insert`](#insert-and-normal-in-text-fields) does this for you in most fields
- While a mode is on, only your Hyprland binds with `submap_universal` work. Add that flag to the binds you want in the app, such as the one that opens your launcher
- After NAVIGATE has started by itself, a bind of your own that uses `hl.dsp.submap("NORMAL")` does nothing in an app without the setting, until you start a mode with `SUPER + V`, `SUPER + SHIFT + V` or `:submap`. HyprVim cannot tell such a bind from a prompt or editor of the ended session that returns late
- After a config reload HyprVim is off, and stays off in the app that has the focus until you leave it and come back

### INSERT and NORMAL in text fields

Set [`auto_insert = true`](01_Configuration.md#auto_insert) and HyprVim follows the text fields while NAVIGATE is on:

- When a text field gets the focus, such as Thunar's path bar or a rename dialog, NAVIGATE becomes INSERT
- `ESC` goes to NORMAL, where you edit the text as in any other app: `dw`, `ciw`, `v`, `p` and so on. `i` goes back to INSERT
- When the field loses the focus or closes, NAVIGATE comes back, from INSERT, NORMAL, VISUAL and a half-typed command alike. In a mark or register menu it waits until you leave the menu
- `ESC` in NORMAL goes to the app. Closing a dialog therefore takes two presses: the first gives NORMAL, the second closes it. Thunar's path bar keeps the focus on `ESC`, so there you stay in NORMAL until you press `i`, press `ENTER` or click on the files
- After `r` and `/`, NAVIGATE comes back as soon as the name or search field closes, so `ENTER` on a new name is enough
- An app with `start = "focus"` starts in INSERT if one of its text fields has the focus. If you come from a text field in another app, INSERT can show for a moment first
- An INSERT you entered with `i` from NAVIGATE is yours: no field ends it. `ESC` returns to NAVIGATE, or to NORMAL if a text field has the focus by then
- Nothing else changes. A field never turns HyprVim on, apps set to `off` ignore it, and so does NORMAL in a text app that you did not start in NAVIGATE. `SUPER + V` in a text field of a file explorer enters NORMAL. If you enter NAVIGATE there with `SUPER + SHIFT + V`, it stays NAVIGATE until you press `i`
- In a session you started with a shortcut, going from such a field to a text app keeps INSERT or NORMAL on there. When you come back to the field you are in INSERT, and NAVIGATE returns once it loses the focus. A session that `start = "focus"` began ends in the text app instead
- After a launcher or prompt you are back in the mode you had in the field. If a field closes while a launcher is open, or the helper program stops, you can be left in INSERT, also from NORMAL. One `ESC` then returns to NAVIGATE. If INSERT comes on at every window switch instead, or NORMAL stays on over the files, the helper was killed outright: reload Hyprland

Five things differ from Vim in the text fields of a file explorer, because its shortcuts and its focus would take your keys to the files:

- `u` does nothing, also in VISUAL. The file explorer takes `CTRL + Z` itself, even in a text field, and undoes the last file operation
- `o` and `O` do nothing, also with `CTRL`, and you stay in NORMAL. They press `ENTER`, which would confirm a rename dialog with whatever name is typed
- The search keys `/`, `?`, `*`, `#`, `n` and `N` do nothing. They press the app's own find shortcut, paste the term and press `ENTER`, which would rename the file in a rename dialog. So `/` in the path bar does not start Thunar's search: leave the bar with a click on the files and press `/` in NAVIGATE. `f`, `F`, `t`, `T`, `;` and `,` work, with the [differences](02_Basics.md#on-the-line) they have everywhere
- HyprVim sends no Up or Down. `j`, `k`, `J` and `K` do nothing, also with a count, after an operator or in VISUAL, and neither `dd` nor `yy` moves down. `2dd`, `2yy` and `2cc` act on the one line. `{` and `}` do nothing either, and `ip` and `ap` select nothing: `dip` and `cip` only return to NORMAL. In a one-line field these keys move the focus to the files. The price is that they do not work in a field with several lines either
- A mouse click cancels a pending operator, such as the `d` of `dw`. In Vim the click would be its motion. A click ends VISUAL too, as it does in Vim

> [!WARNING]
> HyprVim learns about 0.06 seconds late that a field has lost the focus, and later still while the app hangs. Until then it takes your keys for the text. An edit typed right after you leave a field, or while the file explorer does not respond, can still reach the files: `x`, `dd` and a `d` or `D` in VISUAL cut them. A paste with a count, such as `9p`, that is still running can reach them too. After the switch you are in NAVIGATE, where `d` trashes the selected file.

It relies on what the app tells Hyprland, so it is a best effort. Look at the mode before you type where it is known to fall short:

- It cannot run together with fcitx or ibus, because Wayland allows one input method. See [`auto_insert`](01_Configuration.md#auto_insert)
- The switch takes a moment, usually less than 0.1 seconds but up to about 0.3 for a dialog or on a busy machine. A `d` typed right after you open a dialog with the mouse can still trash a file
- A right-click menu over a text field is not reported, so HyprVim stays in INSERT or NORMAL there
- The file name field in Chromium's save dialog is not reported. Press `i` first
- LibreOffice Calc counts the whole sheet as a text field, and Writer does the same with a document and its menus. A NAVIGATE you started by hand in another window becomes INSERT when you switch to them. Terminals do this too. The field never closes there, so NAVIGATE does not come back by itself: press `ESC` and then `SUPER + SHIFT + V`
- A text field that gets the focus behind a popup, in the same window, can stay in NAVIGATE once the popup closes. Press `i` there
- X11 apps that run through XWayland are not expected to report anything, so they work as without the setting
- Of the file managers only Thunar is tested. If another one opens in INSERT and stays there, turn the setting off and [report it](https://github.com/uhs-robert/hyprvim/issues)

### In NAVIGATE Mode

| Key                 | Description                                        |
| ------------------- | -------------------------------------------------- |
| `j` / `k`           | Down / up (with count)                             |
| `l`                 | Open, like `RETURN`                                |
| `h`                 | Parent folder                                      |
| Arrow keys          | Move, also sideways in a grid (with count)         |
| `gg` / `G`          | First / last item                                  |
| `CTRL+D` / `CTRL+U` | Page down / up (with count)                        |
| `RETURN`            | Open                                               |
| `-` or `BACKSPACE`  | Parent folder                                      |
| `SPACE`             | Select or deselect one item and move down          |
| `v`                 | Extend the selection with the motions              |
| `y`                 | Copy the selected files                            |
| `x`                 | Cut the selected files                             |
| `p`                 | Paste                                              |
| `d`                 | Move the selected files to the trash (Delete key)  |
| `r`                 | Rename (F2), then INSERT                           |
| `/`                 | Search (Ctrl+F), then INSERT                       |
| `i`                 | INSERT mode                                        |
| `TAB` / `SHIFT+TAB` | Next / previous part of the window                 |
| `m`, `'`, `` ` ``   | [Marks](04_Advanced.md#-marks), as in NORMAL       |
| `:`                 | [Command mode](#️-command-mode)                     |
| `?`                 | Toggle the [WhichKey](05_WhichKey.md) HUD          |
| `ESC`               | Goes to the app, e.g. to close a menu              |

- That is for apps set to `navigate`. If you entered NAVIGATE by hand in another app, `h` and `l` are the left and right arrow keys and `SPACE` is a plain space, for menus and checkboxes
- NAVIGATE presses the explorer's own shortcuts, so keep their defaults: `Alt+Up` (parent folder), `Return` (open), `F2` (rename), `Ctrl+F` (search), `Delete` (trash), `Ctrl+C`/`X`/`V`, and `Ctrl+Space` with `Ctrl+Up`/`Down` (select one by one). If you remapped one in your explorer, that key does nothing or does something else
- `SPACE` starts a selection that stays while you move: go to the next item with `hjkl` or an arrow key and press `SPACE` again. `y`, `x`, `p`, `d` or `ESC` ends it, and so does a mouse click or moving the focus to another window; `v` ends the same way. If HyprVim was off in the meantime, the first `SPACE` after you return only moves down. In a grid, down is the row below
- While selecting, the submap is `NAV-SELECT` (`SPACE`) or `NAV-VISUAL` (`v`). There `h` and `l` move left and right, `BACKSPACE` returns to NAVIGATE like `ESC`, and `RETURN`, `-`, `r`, `/`, `i`, `:`, `TAB`, `SHIFT+TAB` and the mark keys (`m`, `'`, `` ` ``) do nothing
- After `p` the pasted files are selected, and `SPACE` keeps them. To start a new selection, move first
- `y`, `x`, `p` and `d` act on the first press, so pressing `d` twice can trash two files
- `ESC` after `v` or `SPACE` ends the selecting but keeps the files selected, so `d` still acts on all of them; the next motion clears the selection
- After clearing a `v` selection with `ESC`, move once before you press `v` again. In the icon and compact views the old range can come back otherwise
- After `r` or `/`, type as usual and press `ESC` to return to NAVIGATE. With [`auto_insert`](#insert-and-normal-in-text-fields), `ESC` gives NORMAL in the field, and NAVIGATE comes back by itself when the field closes
- Copied and cut files skip [registers](04_Advanced.md#-registers) and stay on the clipboard when you exit HyprVim
- There is no undo key and no permanent delete. Where a folder has no trash, the file explorer itself may ask to delete for good

## 🚀 Launchers and Popups

While a launcher or popup has the keyboard, HyprVim steps aside in every mode: each key reaches the launcher and nothing happens in the window behind it. When it closes, the mode comes back with its count and selection. A mouse click in the meantime ends a `SPACE` or `v` selection, as it does without a launcher. If another window has the focus by then, you get the mode that suits that window. This needs Hyprland 0.57 or newer.

- `SUPER + V` pressed in the launcher leaves the waiting mode, so it does not come back. With no mode on, it starts one that waits until the launcher closes
- A bar or panel that is only visible changes nothing

Some popups share the keyboard with the window behind them, and Hyprland does not say which of the two has it. HyprVim assumes the popup has it from when it opens, or from a key pressed with the pointer over it, until it closes or a window gets the focus. A popup that opened without the keyboard, as on hover, and can take it later counts from the next key. That guess can be wrong in these cases:

- You move the pointer from the popup back to the window while the popup stays open. The mode can stay off, and keys reach the app as plain typing. Close the popup, or focus another window and come back
- A bar that can take the keyboard starts, or starts to accept it, while you work. The mode can stay off until the focus changes. A large overlay that is partly click-through can pause it too, when the pointer is over it
- With `mouse_refocus = false` in Hyprland, you move the pointer over such a popup that was already open and leave it before typing. The popup keeps the keyboard, but HyprVim still takes the keys. Press a key with the pointer over the popup, or close it

## ⌨️ Command Mode

### Entering COMMAND from NORMAL

| Key | Description          |
| --- | -------------------- |
| `:` | Enter command mode   |

Press `:` from NORMAL or NAVIGATE mode to enter COMMAND mode.

Command mode provides powerful window management, workspace navigation, and system control.

`:help` lists the commands, and `:help <command>` jumps to one. `:help keys` lists the keys that are bound, as [`gh`](02_Basics.md#-the-key-list) does.

Separate commands with `|` to run several at once, e.g. `:float on | center | opacity 0.9`. They run in order and stop at the first that fails; write `\|` for a literal pipe. Shell (`:!`, `:silent !`) and substitute (`:%s/`) lines are never split.

`:!cmd` runs a shell command and shows what it printed, and `:silent !cmd` launches it detached without showing anything, e.g. `:silent !firefox`. Tab after `!` completes command names from your `$PATH`.

A bare number focuses that workspace, so `:3` goes to workspace 3. `:set` completes values as well as names: Tab after an option shows its current value, its default and its range, or its choices.

Press `Escape` to dismiss the bar without running anything. While the completion menu is open, `Escape` closes the menu first and leaves you at the prompt.

Press `Tab` to complete. With [fzf](https://github.com/junegunn/fzf) installed, the prompt bar expands into a searchable menu of commands and their descriptions; `Tab` and `Shift+Tab` move through the list. Pressing `Tab` again after a command name completes its arguments: live workspace and monitor lists, window properties, and the accepted range for free-form values such as `:opacity` (0-1). Searching matches descriptions as well as names, so typing `close` finds `:q`, `:qa` and `:only`. Aliases are searchable but listed beside the command they point at instead of as separate entries. Without fzf, `Tab` cycles through prefix matches instead. When the menu is wide enough, each command shows its usage between the name and the description, e.g. `<A [I] [F] | reset [WINDOW]>`, where `<>` is required and `[]` optional.

`Enter` on a command that still lacks a required argument does not run it: the bar keeps the line and shows what the command needs, e.g. `opacity needs: <A [I] [F] | reset [WINDOW]>`.

### File Operations

| Command | Description                                 |
| ------- | ------------------------------------------- |
| `:w`    | Save file (Ctrl+S)                          |
| `:wq`   | Save and quit                               |
| `:q`    | Quit window (allows app to prompt for save) |
| `:q!`   | Force quit window (kill immediately)        |
| `:qa`   | Quit all windows in current workspace       |
| `:qa!`  | Force quit all windows in current workspace |

### Window Management

| Command                  | Description                            |
| ------------------------ | -------------------------------------- |
| `:split`, `:sp`          | Split window horizontally              |
| `:vsplit`, `:vsp`, `:vs` | Split window vertically                |
| `:only`                  | Close all other windows (keep current) |

### Window States

| Command              | Description                  |
| -------------------- | ---------------------------- |
| `:float`, `:f`       | Toggle floating mode         |
| `:fullscreen`, `:fs` | Toggle fullscreen            |
| `:pin`               | Pin window to all workspaces |
| `:center`, `:c`      | Center floating window       |
| `:pseudo`            | Toggle pseudo-tiling         |

### Workspace Navigation

| Command        | Description                                |
| -------------- | ------------------------------------------ |
| `:workspace_next`, `:tabn`, `:tn` | Next workspace          |
| `:workspace_prev`, `:tabp`, `:tp` | Previous workspace      |
| `:workspace <num>`, `:ws` | Switch to workspace number (e.g., `:ws 3`) |
| `:move_workspace <num>` | Move window to workspace (e.g., `:move_workspace 5`) |

### System Control

| Command         | Description            |
| --------------- | ---------------------- |
| `:reload`, `:r` | Reload Hyprland config |
| `:lock`         | Lock screen            |
| `:logout`       | Exit Hyprland (asks first) |

### Visual

| Command            | Description                                       |
| ------------------ | ------------------------------------------------- |
| `:opacity <value>` | Set window opacity 0.0-1.0 (e.g., `:opacity 0.8`), or adjust it with `:opacity +0.1` |

### App Launching

| Command       | Description               |
| ------------- | ------------------------- |
| `:edit`, `:e` | Open the editor in a terminal |
| `:terminal`, `:t` | Open a terminal           |

### Utilities

| Command       | Description                              |
| ------------- | ---------------------------------------- |
| `:help`, `:h` | Show the command reference               |
| `:%s`, `:s`   | Open native find/replace dialog (Ctrl+H) |

> [!NOTE]
> `%s` only opens the native find/replace dialog. Implementing a scripted find/replace is not only unreliable but also less efficient and could break formatting. You may need to [TAB] through the interface or [drive the mouse cursor with your keyboard](https://git.sr.ht/~brocellous/wl-kbptr) to complete the operation.

### Command Examples

```
:w              - Save current file
:wq             - Save and close window
:float          - Toggle floating mode for current window
:ws 3           - Switch to workspace 3
:move_workspace 5 - Move current window to workspace 5
:opacity 0.7    - Set window to 70% opacity
:opacity -0.1   - Make the window 10% more transparent
:opacity 0.8 address:0x1234 - Set another window's opacity without focusing it
:reload         - Reload Hyprland configuration
```

## 🧩 Quickshell Prompt

With `prompt.frontend = "quickshell"`, HyprVim hands every prompt (`:`, `/`, `?`, `R` and the `y/N` confirmations) to your running [Quickshell](https://quickshell.org) config instead of spawning a terminal. HyprVim still runs everything: the bar only edits a line and hands it back, and `:!cmd` output is produced by HyprVim and only displayed by the bar. When no instance answers, the terminal bar opens instead.

For a working start, copy the reference component from [extras/quickshell](../../extras/quickshell) into your config.

### IPC

Your Quickshell config implements one `IpcHandler` with target `hyprvim_prompt`:

| Function                     | Called when                                                                                            |
| ---------------------------- | ------------------------------------------------------------------------------------------------------ |
| `open(path: string): string` | A prompt or command output should appear; read the JSON spec at `path`. Return `ok` once it is shown |
| `close()`                    | The prompt should go away; treat it as a cancel                                                        |

HyprVim runs `<which_key.quickshell_ipc> call hyprvim_prompt open <path>` from a background shell. Anything other than `ok` on stdout, including an instance without the target, opens the terminal bar instead.

### Answering

Every spec carries a `callback`, a Lua call such as `_hv_cb_7("quickshell")`. Dispatch it exactly once, when the prompt ends:

1. On submit, write the entered line to `result_path` (no trailing newline needed).
2. On cancel, write nothing.
3. Run `hyprctl dispatch '<callback>'`.

An empty or missing result file is a cancel. HyprVim then reads the line, records it in the history file and runs it, the same way it does for the terminal bar. For an `output` spec there is nothing to write; dispatch the callback when the output is dismissed so HyprVim can restore the mode.

### Spec

The spec is written to `$XDG_RUNTIME_DIR/hyprvim/tmp/` before each `open` and removed after the callback runs.

```json
{
  "version": 1,
  "kind": "input",
  "title": "Command",
  "label": ":",
  "text": "",
  "chain": true,
  "completions": [
    { "name": "float", "desc": "toggle floating", "takes_args": true, "min_args": 0, "usage": "[on|off|toggle]", "aliases": ["f"] },
    { "name": "move", "desc": "move window by pixels", "takes_args": true, "min_args": 2, "usage": "<X Y>", "aliases": [] }
  ],
  "args": {
    "float": [{ "hint": "", "optional": false, "values": [["on", "force floating"]], "source": "" }],
    "tag": [
      { "hint": "tag name", "optional": false, "values": [], "source": "" },
      { "hint": "window, optional", "optional": true, "values": [], "source": "hyprctl clients ..." }
    ]
  },
  "shell_source": "compgen -c | sort -u",
  "history": ["float on", "ws 3"],
  "result_path": "/run/user/1000/hyprvim/tmp/prompt-input-...",
  "callback": "_hv_cb_7(\"quickshell\")",
  "theme": { "bg_core": "#070C13", "primary": "#7FA3C9", "base_font_size": "12px" }
}
```

| Field          | Meaning                                                                                                                                                                                                            |
| -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `version`      | Spec format version, bumped on incompatible changes                                                                                                                                                                |
| `kind`         | `input` for a prompt, `output` for `:!cmd` output                                                                                                                                                                  |
| `title`        | `Command`, `Find`, `Replace`, `Tag`, `Function`, `Shell` or `Prompt`                                                                                                                                               |
| `label`        | Prompt text drawn before the line, e.g. `:` or `Log out? [y/N] `                                                                                                                                                   |
| `text`         | Initial line; for `output`, the command that ran                                                                                                                                                                   |
| `chain`        | Complete only the command after the last `\|`, as the line may chain several                                                                                                                                       |
| `completions`  | Command names with a description, whether they take arguments (insert a trailing space), `min_args`, `usage` and aliases (searchable, not listed)                                                                  |
| `args`         | Per command, one entry per argument position: `hint` for free-form values, `optional`, `values` as `[value, description]` pairs, and `source`, a shell command printing `value<TAB>description[<TAB>insert]` lines |
| `shell_source` | Shell command listing executables, for completion after `!` or `silent !`; empty when not offered                                                                                                                  |
| `submit_char`  | Character that submits the line as `Enter` does, without being part of it. Only the tag prompt of a surround has one, `>`                                                                                          |
| `history`      | Earlier entries of this prompt, oldest first                                                                                                                                                                       |
| `result_path`  | Where the entered line goes                                                                                                                                                                                        |
| `output_path`  | `output` only: file holding the command's combined stdout and stderr, with `[exit N]` appended on failure                                                                                                          |
| `callback`     | Lua call to dispatch once, see above                                                                                                                                                                               |
| `theme`        | Every `$variable` from `theme.conf`, as strings                                                                                                                                                                    |

`min_args` counts the leading arguments a command cannot run without: hold `Enter` until that many are typed and show the `usage` instead, the way the terminal bar does. It is 0 for commands that also run bare, like `:float`, and a spec without it should be read as 0. `usage` is a short signature such as `<A [I] [F] | reset [WINDOW]>`, `<>` required and `[]` optional, and empty for commands without arguments. An argument position with `optional` set may be left out, and only optional positions follow it.

Run a `source` with `bash -c`, setting `HV_ARGS` to the arguments typed before its position, and only when that position is being completed: it may be slow. The third field, when present, is what gets inserted instead of the first.

`:!cmd` output is collected before the bar opens, so a long-running command shows nothing until it exits, and interactive programs need a terminal (`:terminal`). Commands with no output never open the bar.

<!-- Page Nav -->
<div align=right><a href="04_Advanced.md"><i><b>>> Next: Go to Advanced</b></i></a></div>
<!-- Page Nav -->
