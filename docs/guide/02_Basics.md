Basic commands required for Vim movement, navigation, operators, counts, and text editing.

## 💻️ Enter Vim Mode

**Default:** The activation chord is `SUPER + V`, which enters NORMAL mode from Hyprland. In a file explorer it enters [NAVIGATE mode](03_Modes.md#-navigate-mode) instead, and `SUPER + SHIFT + V` enters NAVIGATE mode in any app.

> [!IMPORTANT]
> This is configured in `setup({ keys = { ... } })` per [Configuration](01_Configuration.md#configuration).

## 📍 Navigation

| Key         | Description                              |
| ----------- | ---------------------------------------- |
| `H`         | Move left (with count)                   |
| `BACKSPACE` | Move left (with count)                   |
| `J`         | Move down (with count)                   |
| `K`         | Move up (with count)                     |
| `L`         | Move right (with count)                  |
| `SHIFT+H`   | Jump to line start                       |
| `SHIFT+L`   | Jump to line end                         |
| `SHIFT+J`   | Move down and to line start (with count) |
| `SHIFT+K`   | Move up and to line start (with count)   |
| `CTRL+H`    | Ctrl left (with count)                   |
| `CTRL+J`    | Ctrl down (with count)                   |
| `CTRL+K`    | Ctrl up (with count)                     |
| `CTRL+L`    | Ctrl right (with count)                  |

### Text Movement

| Key                  | Description                    |
| -------------------- | ------------------------------ |
| `B`                  | Move back word (with count)    |
| `E`                  | Move to word end (with count)  |
| `W`                  | Move forward word (with count) |
| `SHIFT+B`            | Move back WORD (with count)    |
| `SHIFT+E`            | Move to WORD end (with count)  |
| `SHIFT+W`            | Move forward WORD (with count) |
| `SHIFT+BRACKETLEFT`  | Jump to paragraph start ({)    |
| `SHIFT+BRACKETRIGHT` | Jump to paragraph end (})      |

### Line Movement

| Key           | Description                        |
| ------------- | ---------------------------------- |
| `SHIFT+MINUS` | Jump to first non-blank (^)        |
| `SHIFT+6`     | Jump to first non-blank (^)        |
| `0`           | Jump to line start or append digit |
| `SHIFT+4`     | Jump to line end ($)               |

### Page/Document Movement

| Key           | Description                        |
| ------------- | ---------------------------------- |
| `SHIFT+G`     | Document end, or line [count]      |
| `SHIFT+GRAVE` | Jump to document end (~)           |
| `CTRL+D`      | Scroll down half page (with count) |
| `CTRL+F`      | Scroll down full page (with count) |
| `CTRL+U`      | Scroll up half page (with count)   |
| `CTRL+B`      | Scroll up full page (with count)   |

### Go Motions (g prefix)

| Key       | Description                                               |
| --------- | --------------------------------------------------------- |
| `E`       | Move to end of previous word (ge, with count)             |
| `SHIFT+T` | Go to previous tab (gT)                                   |
| `T`       | Go to next tab (gt)                                       |
| `G`       | Go to document start, or line [count] (gg)                |
| `M`       | Show marks list (gm)                                      |
| `S`       | [Surround](04_Advanced.md#-surround) the word (gs)        |
| `H`       | Show the [key list](#-the-key-list) (gh)                  |
| `N`       | Edit in Vim/Nvim, opening in NORMAL mode (gn)             |
| `I`       | Edit in Vim/Nvim, opening in INSERT mode (gi)             |

Differences from vim: `gs` sleeps there, and the vim-surround plugin has no `gs`. In HyprVim it is a shortcut for `ysiw`. `gh` starts Select mode there. HyprVim has no Select mode and opens the key list instead.

`gn` and `gi` differ from Vim, where `gn` selects the next search match and `gi` inserts where INSERT mode was last left. See [Edit Text in Vim/Nvim](04_Advanced.md#%EF%B8%8F-edit-text-in-vimnvim).

## 🚫 Cancelling a Command

Some keys open a menu that waits for another key, such as `g`, `d`, `c`, `y`, `r`, `f`, `m` and `"` in NORMAL, or `g`, `i` and `a` in VISUAL. If the key you type next is not in the menu, the command is cancelled, as in Vim: the text stays as it is, the count and the register are dropped, and you are back in the mode you came from. In VISUAL the selection stays. `ESC` does the same, and so does the letter of a mark that is not set. The key after that is a new command.

`SPACE` opens or closes [WhichKey](05_WhichKey.md) in most menus, and `BACKSPACE` goes back to the menu or mode before. Back in a mode the count and the register are gone, as after `ESC`, and back in a menu, as in `di` `BACKSPACE`, the command goes on. Modifiers alone, mouse clicks and the wheel leave the menu open.

Differences from Vim:

- A Vim command that HyprVim does not have cancels too, such as `dj`, `d}`, `ci"`, `dit`, `g0`, `gj`, `"A` and `r` with `ENTER`. What you type after it runs as commands, so after `ci"` do not type the new text
- On the keypad every key cancels, where Vim takes a digit as a count, a register or a character
- Keys together with `ALT` or `SUPER`, and keys that a US keyboard does not have, leave the menu open
- So do `CTRL+SHIFT` with any key, `CTRL` with anything but a letter or `[`, and `SHIFT` with a key that types nothing, such as `DELETE` or `F1`, except for `ENTER`, `TAB` and the arrows
- `PRINT`, `PAUSE`, `MENU`, `F13` and up and the media keys leave it open as well

## ❓ The Key List

`gh` in NORMAL, or `:help keys`, lists the keys that are bound right now, grouped by mode. It opens read-only in the same window as `:help`: close it with `:q`, and you are back in the app in NORMAL (after `:help keys`, in the mode that you typed it in).

The list is built each time it opens, so it has your [`keymaps`](01_Configuration.md#keymaps) too. A key without a `desc` is left out, and so are some that repeat a row, which the top of the list names. The keys of a menu, such as the one behind `d`, are shown after the key whose description names the menu, here `+Delete`. If your keymaps leave no key with that description, they get a heading of their own. Keys that do the same thing share a row. The list needs `lua` and `jq`. The `lua` must be 5.2 or later, or LuaJIT, because HyprVim's loader uses `package.searchpath`, which Lua 5.1 does not have.

## 🔢 Counts

Type numbers before motions/operators to repeat them:

- `5j` - Move down 5 lines
- `10w` - Move forward 10 words
- `3dw` or `d3w` - Delete 3 words. Counts before and after the operator multiply: `2d3w` deletes 6
- `2dd`, `4yy`, `2cc` - Delete, yank or change that many lines, from the current one down

Differences from vim:

- A line is a row on screen, so a wrapped line counts once for each of its rows
- `5gg` and `5G`, in NORMAL and VISUAL, put the cursor at the start of row 5, where Vim goes to the first non-blank. They and `5ge` count at most 1000, also with a higher [`max_count`](01_Configuration.md#configuration). A terminal ignores the count on `gg` and `G`. In a text field of a file explorer, which has one line, they go to its start
- In VISUAL, a count past the end, such as `v50gg` in a short text, stops at the end of the last row
- In a one-line field such as an address bar, `5G` can pick a suggestion or move to another field, as `5j` can
- `ge` from the start of a word or from a space goes one word too far. With a count in NORMAL, that happens again at each one-letter word, so `5ge` can go about ten words ([#86](https://github.com/uhs-robert/hyprvim/issues/86))
- On a busy machine, a key typed right behind a counted `gg`, `G` or `ge`, within about 30 ms, can act before it, as with a counted `j`
- `d$`, also with `c` and `y`, ignores a count
- A count before `gg` or `G` after `d`, `c` or `y`, as in `d5G` or `5dgg`, or in line-wise visual mode, cancels the command. Nothing is edited, and the selection of line-wise visual mode stays as it is
- On the last line, `2dd`, `2yy` and `2cc` act on that line. Vim does nothing when there is no line below
- After `yy`, with or without a count, the cursor is below the yanked lines. Vim leaves it where it was
- With a count above 50 the register fills later, about 4 seconds after `999dd`. A `p` typed before then pastes the new text, but a `p` from another register can paste the wrong text. That `p`, another delete or yank, `r`, or leaving vim mode can also put the wrong text in the register. In a Qt editor a count near 1000 can take even longer, and the register then keeps its old text
- In an app that is slow to cut or copy, a second `dd` or leaving vim mode right after the first can save the old clipboard text to the register

## ✂️ Operators

### Delete

| Key       | Description                                 |
| --------- | ------------------------------------------- |
| `SHIFT+D` | Delete to line end                          |
| `SHIFT+X` | Delete char before cursor (with count)      |
| `X`       | Delete char in front of cursor (with count) |
| `d`       | Start d-motion (see below)                  |

### Change (Delete and enter insert)

| Key       | Description                |
| --------- | -------------------------- |
| `SHIFT+C` | Change to line end         |
| `c`       | Start c-motion (see below) |

### Yank (Copy)

| Key       | Description                |
| --------- | -------------------------- |
| `P`       | Paste after cursor         |
| `SHIFT+P` | Paste before cursor        |
| `y`       | Start y-motion (see below) |

### Operator + Motion

- `d` - Delete with motion (`dw`, `dd`, `diw`)
- `c` - Change with motion (`cw`, `cc`, `ciw`)
- `y` - Yank with motion (`yw`, `yy`, `yiw`)

`ys` and a motion put the text between brackets, quotes or tags: `ysiw"`, `yss)`. See [Surround](04_Advanced.md#-surround).

`d`, `c` and `y` also take a character on the line: `dfx`, `ct(`, `yFx`, `d;`. See [Delete, change and yank up to a character](#delete-change-and-yank-up-to-a-character).

### Text Objects

Text objects allow you to operate on semantic units:

- `iw` - **Inner word** (word without surrounding whitespace)
- `aw` - **Around word** (word with surrounding whitespace)
- `ip` - **Inner paragraph** (paragraph without blank lines)
- `ap` - **Around paragraph** (paragraph with blank lines)

**Example usage:**

```text
dw          - Delete word (from cursor to end)
3dw         - Delete 3 words
dd          - Delete line
2dd         - Delete 2 lines
d3w         - Delete 3 words
d$          - Delete to end of line
diw         - Delete inner word (entire word under cursor)
daw         - Delete around word (word + whitespace)
ciw         - Change inner word (delete and enter insert)
caw         - Change around word
yy          - Yank (copy) line
4yy         - Yank 4 lines
yiw         - Yank inner word
ysiw)       - Put the word in parentheses
yss"        - Put the line in quotes
```

## 📄 Common Edit Actions

### Undo/Redo

| Key      | Description |
| -------- | ----------- |
| `U`      | Undo        |
| `CTRL+R` | Redo        |

> [!NOTE]
> Undo/redo depends on application support for Ctrl+Z / Ctrl+Y.

### Replace

- `r` - Replace character (r<char>)
- `SHIFT+R` - Replace forward (R)

#### Replace Operations

| Key        | Description                                          |
| ---------- | ---------------------------------------------------- |
| `r<char>`  | Replace character under cursor instantly (no prompt) |
| `5r<char>` | Replace 5 characters with the same character         |
| `R`        | Replace forward with string (prompts for text)       |

#### Replace Examples

```text
rx              - Replace current character with 'x'
5ra             - Replace next 5 characters with 'aaaaa'
R → "hello"     - Replace next 5 characters with "hello"
```

### Indent

| Key            | Description       |
| -------------- | ----------------- |
| `SHIFT+PERIOD` | Indent line (>)   |
| `SHIFT+COMMA`  | Unindent line (<) |

## 🔍 Find

### On the line

`f`, `F`, `t` and `T` wait for one character and move to it within the line, without a prompt. If the character is not there, the cursor stays.

| Key         | Description                                         |
| ----------- | --------------------------------------------------- |
| `F`         | To the next match of a character (f), with count    |
| `SHIFT+F`   | To the previous match (F), with count               |
| `T`         | Next to the next match, in front of it (t)          |
| `SHIFT+T`   | Next to the previous match, behind it (T)           |
| `SEMICOLON` | Repeat the last of these (;), with count            |
| `COMMA`     | Repeat it in the opposite direction, with count (,) |

```text
fx          - Go to the next 'x' on the line
3fx         - Go to the third 'x'
t(          - Go right in front of the next '('
```

HyprVim selects the text up to the line end or start, reads it and moves the cursor with the arrow keys. This empties the primary selection, which the middle mouse button pastes. The `*` register is that selection, so it is emptied too. The clipboard and the other registers stay as they are.

Differences from vim:

- On a wrapped line only the row that you see is searched
- Keys typed before the cursor lands are ignored. That takes about 0.04 seconds, longer on a busy machine, and 0.3 seconds when the cursor is already at the end that it searches towards. `SUPER+ESC` leaves HyprVim once the cursor has landed
- In some password fields, or while an app hangs, the cursor can jump to the end or start of the line
- On an empty line in Firefox, `f` and `t` go to the line above
- After some Hindi letters the cursor lands one character too far. On a line that starts with Hebrew it lands wrong in Firefox and does not move in GTK 4 apps
- The characters are those of a US keyboard, as for `r`. On another layout some keys search for the character that a US keyboard has there

In a terminal the keys go to the program in it, as other motions do.

#### Delete, change and yank up to a character

`d`, `c` and `y` work with all six keys. The count can stand before the operator, after it or in both places, and a register can come first.

```text
dfx         - Delete up to and including the next 'x'
ct(         - Change up to the next '('
yFx         - Yank back to the previous 'x'
2dfx, d2fx  - Delete up to and including the second 'x'
d;          - Delete up to the next match of the last f, F, t or T
"adfx       - Delete into register a
```

If the character is not there, nothing changes and `c` stays in NORMAL. The differences above apply here too, and there are more:

- Keys typed before the edit is done are ignored. After `cfx` or `ctx` that costs the first letter if you type it within about 0.07 seconds of the `x`, a very fast roll. At 0.08 seconds and slower that is rare on a quiet machine and more likely on a busy one, mostly in Firefox and Electron apps. A far target takes longer: in GTK 4 about 0.1 seconds at 100 characters and 0.4 seconds at 250. `SUPER+ESC` in that time cancels the edit and leaves HyprVim
- If Hebrew, Arabic or Hindi and related letters are between the cursor and the end of the line (for `F` and `T` the start), nothing changes, because apps disagree on how the arrow keys pass them. On a line that starts with Hebrew or Arabic, nothing may change either, and in GTK and Qt apps the cursor then goes to the end of the line
- The primary selection, and so the `*` register, is emptied, unless you yank or delete into `*`
- In Chromium's password fields nothing is cut or copied, and after `d` and `c` the text stays selected, as with `dw`
- LibreOffice Writer also removes a space next to a word that you cut, as with `dw`
- If another window gets the focus before the edit, it is cancelled

In a terminal the keys go to the program in it. After `c` HyprVim is then in INSERT, so what you type gets there too. A register typed first has no effect there.

### In the document

`/` and `?` open HyprVim's built-in prompt in the configured terminal from `applications.terminal`, or in Quickshell with `prompt.frontend = "quickshell"` (see [Configuration](01_Configuration.md#prompt)).

| Key           | Description                       |
| ------------- | --------------------------------- |
| `SLASH`       | Search forward (/)                |
| `SHIFT+SLASH` | Search backward (?)               |
| `SHIFT+8`     | Search selected word forward (\*) |
| `SHIFT+3`     | Search selected word backward     |
| `N`           | Find next match (n)               |
| `SHIFT+N`     | Find previous match (N)           |

> [!NOTE]
> These operations all rely on the application supporting [CTRL + F]. The `n` and `N` commands use [F3] and [SHIFT + F3] respectively.

## 🚪 Exiting

| Key                 | Description                                                      |
| ------------------- | ---------------------------------------------------------------- |
| `ESC`               | Return to NORMAL or NAVIGATE mode from any mode                  |
| `leader + activate` | Enter NORMAL mode (NAVIGATE in a file explorer), or exit HyprVim |
| `leader + navigate` | Enter NAVIGATE mode, from Hyprland or from NORMAL                |
| `leader + exit`     | Exit Vim mode entirely (back to Hyprland)                        |

The default chords are `SUPER + V`, `SUPER + SHIFT + V` and `SUPER + ESCAPE`. In NORMAL and NAVIGATE mode `ESC` goes to the app. With `auto_insert`, `ESC` in a [text field](03_Modes.md#insert-and-normal-in-text-fields) gives NORMAL also in a file explorer, and `SUPER + V` enters NORMAL there.

---

<div align=right><a href="03_Modes.md"><i>>> Next: Go to Modes</i></a></div>
