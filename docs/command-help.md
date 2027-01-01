# HyprVim Command Reference (`:`)

Press `:` in NORMAL or NAVIGATE mode, type a command and press Enter. `Escape` dismisses the bar and `Up` recalls earlier commands.

- **Tab completes.** With [fzf](https://github.com/junegunn/fzf) installed it opens a searchable menu of commands and what they do; search matches descriptions too, so `close` finds `:q` and `:only`. Without fzf, Tab cycles matches.
- **Arguments complete too.** Tab after a command offers its values: open windows and workspaces, monitors, layouts, the current value and range of any `:set` option.
- **Chain commands** with `|`: `:float on | center | opacity 0.9` runs all three and stops at the first that fails.
- **Adjust instead of set.** A leading `+` or `-` changes a value relatively: `:opacity -0.1`, `:gaps +2`.
- **Target any window.** A trailing selector acts on another window without focusing it: `:opacity 0.8 address:0x1234`.
- **Reach anything else** with `:set OPTION VALUE` for any Hyprland option and `:layoutcmd` for commands your layout provides.

## File / Window

| Command | Description                                                  |
| ------- | ------------------------------------------------------------ |
| `:w`    | Save window (Ctrl+S) _(alias: `save`, `write`)_              |
| `:wq`   | Save, then close window _(alias: `save_quit`, `write_quit`)_ |
| `:q`    | Close window _(alias: `close`, `quit`)_                      |
| `:q!`   | Kill window _(alias: `kill`)_                                |
| `:qa`   | Close every window in workspace _(alias: `close_workspace`)_ |
| `:qa!`  | Kill every window in workspace _(alias: `kill_workspace`)_   |
| `:only` | Close every other window in workspace                        |

## Layout

| Command                             | Description                                        |
| ----------------------------------- | -------------------------------------------------- |
| `:split`                            | Preselect next window below _(alias: `sp`)_        |
| `:vsplit`                           | Preselect next window right _(alias: `vs`, `vsp`)_ |
| `:float`                            | Toggle floating _(alias: `f`)_                     |
| `:float on\|off\|toggle`            | Set the floating state                             |
| `:fullscreen`                       | Toggle fullscreen _(alias: `fs`)_                  |
| `:fullscreen fullscreen\|maximized` | Set the fullscreen mode                            |
| `:pin`                              | Toggle pin above workspaces                        |
| `:center`                           | Center window _(alias: `c`)_                       |
| `:pseudo`                           | Toggle pseudotiling                                |
| `:zorder top\|bottom`               | Alter the window z-order                           |
| `:swap DIR`                         | Swap window in a direction                         |

## Navigation

| Command            | Description                                          |
| ------------------ | ---------------------------------------------------- |
| `:window SELECTOR` | Focus a window by selector _(alias: `focus`)_        |
| `:next`            | Focus the next window                                |
| `:prev`            | Focus the previous window                            |
| `:workspace N`     | Focus a workspace _(alias: `ws`)_                    |
| `:workspace_next`  | Focus the next workspace _(alias: `tabn`, `tn`)_     |
| `:workspace_prev`  | Focus the previous workspace _(alias: `tabp`, `tp`)_ |
| `:monitor NAME`    | Focus a monitor _(alias: `mon`)_                     |
| `:special NAME`    | Toggle a special workspace                           |

## Groups

| Command           | Description                                 |
| ----------------- | ------------------------------------------- |
| `:group`          | Toggle the window into a group              |
| `:group_next`     | Focus the next window in the group          |
| `:group_prev`     | Focus the previous window in the group      |
| `:group_window N` | Focus a window in the group by number       |
| `:group_move DIR` | Move the window into a group in a direction |
| `:group_lock`     | Lock or unlock the group                    |

## Window Move

| Command              | Description                                                    |
| -------------------- | -------------------------------------------------------------- |
| `:move X Y`          | Move window by pixels                                          |
| `:move_workspace N`  | Move window to a workspace _(alias: `move_to_workspace`)_      |
| `:move_workspace! N` | Move window to a workspace, keep focus here _(alias: `move!`)_ |
| `:move_monitor NAME` | Move window to a monitor _(alias: `send_monitor`)_             |
| `:move_special NAME` | Move window to a special workspace _(alias: `send_special`)_   |

## Window Resize

| Command            | Description                                   |
| ------------------ | --------------------------------------------- |
| `:resize_width N`  | Shrink the width _(alias: `resize`)_          |
| `:resize_height N` | Shrink the height _(alias: `vresize`)_        |
| `:size W H`        | Set the window size _(alias: `resize_exact`)_ |

## Window Properties

| Command                                | Description                                                         |
| -------------------------------------- | ------------------------------------------------------------------- |
| `:opacity A [I] [F] \| reset [WINDOW]` | Set window opacity; +/- adjusts                                     |
| `:opacity_active V [WINDOW]`           | Set active opacity; +/- adjusts _(alias: `active_opacity`)_         |
| `:opacity_inactive V [WINDOW]`         | Set inactive opacity; +/- adjusts _(alias: `inactive_opacity`)_     |
| `:opacity_fullscreen V [WINDOW]`       | Set fullscreen opacity; +/- adjusts _(alias: `fullscreen_opacity`)_ |
| `:dim`                                 | Toggle window dimming                                               |
| `:dim on\|off [WINDOW]`                | Set window dimming                                                  |
| `:prop PROP VALUE [WINDOW]`            | Set a window property                                               |
| `:tag NAME [WINDOW]`                   | Tag the window; +name adds, -name removes                           |
| `:untag`                               | Clear every tag from the window                                     |
| `:untag WINDOW`                        | Clear every tag from another window                                 |
| `:swallow`                             | Toggle swallowed windows visible                                    |

## Workspace

| Command                     | Description                         |
| --------------------------- | ----------------------------------- |
| `:rename NAME`              | Rename the current workspace        |
| `:gaps N`                   | Set gaps in and out; +/- adjusts    |
| `:workspace_monitor NAME`   | Move this workspace to a monitor    |
| `:workspace_swap NAME NAME` | Swap the workspaces of two monitors |

## Configuration

| Command                 | Description                                                     |
| ----------------------- | --------------------------------------------------------------- |
| `:set OPTION VALUE`     | Set any Hyprland option                                         |
| `:layout NAME`          | Set the tiling layout                                           |
| `:layoutcmd CMD [ARGS]` | Run a command the active layout provides _(alias: `layoutmsg`)_ |

## System

| Command            | Description                                                   |
| ------------------ | ------------------------------------------------------------- |
| `:reload`          | Reload hyprland config _(alias: `r`)_                         |
| `:renderer_reload` | Reload the renderer, e.g. after a monitor change              |
| `:submap NAME`     | Switch to a HyprVim mode or one of your submaps               |
| `:lock`            | Lock the session                                              |
| `:update`          | Update hyprvim                                                |
| `:logout`          | Log out of the session, after confirming                      |
| `:reboot`          | Restart the machine, after confirming _(alias: `restart`)_    |
| `:shutdown`        | Power off, after confirming _(alias: `poweroff`)_             |
| `:picker`          | Pick a color to the clipboard _(alias: `hyprpicker`, `pick`)_ |

## Apps

| Command         | Description                                                     |
| --------------- | --------------------------------------------------------------- |
| `:edit`         | Open the editor in a terminal _(alias: `e`)_                    |
| `:terminal`     | Open a terminal _(alias: `t`)_                                  |
| `:help`         | Show the command reference _(alias: `h`)_                       |
| `:help COMMAND` | Show a command's reference entry, or the bound keys with `keys` |
| `:marks`        | List the marks that are set                                     |

## Shell

| Command        | Description                                                                      |
| -------------- | -------------------------------------------------------------------------------- |
| `:!cmd`        | Run a shell command and show its output, e.g. `:!ls`                             |
| `:silent !cmd` | Launch a shell command detached, without showing output, e.g. `:silent !firefox` |

## Search / Replace

| Command | Description                                  |
| ------- | -------------------------------------------- |
| `:%s/`  | Trigger the editor find and replace (Ctrl+H) |

## Prompt

| Command  | Description                                                                                           |
| -------- | ----------------------------------------------------------------------------------------------------- |
| `Tab`    | Complete; with fzf installed this opens a searchable menu, and a second Tab completes arguments       |
| `Escape` | Dismiss the command bar without running anything                                                      |
| `a \| b` | Run commands in order, stopping at the first that fails; a backslash before the pipe makes it literal |
| `N`      | Focus workspace N, e.g. :3                                                                            |
