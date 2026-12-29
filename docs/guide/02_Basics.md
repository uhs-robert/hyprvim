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
| `SHIFT+G`     | Jump to document end               |
| `SHIFT+GRAVE` | Jump to document end (~)           |
| `CTRL+D`      | Scroll down half page (with count) |
| `CTRL+F`      | Scroll down full page (with count) |
| `CTRL+U`      | Scroll up half page (with count)   |
| `CTRL+B`      | Scroll up full page (with count)   |

### Go Motions (g prefix)

| Key       | Description                                               |
| --------- | --------------------------------------------------------- |
| `E`       | Move to end of previous word (ge)                         |
| `SHIFT+T` | Go to previous tab (gT)                                   |
| `T`       | Go to next tab (gt)                                       |
| `G`       | Go to document start (gg)                                 |
| `SHIFT+G` | Go to document end (G)                                    |
| `M`       | Show marks list (gm)                                      |

## 🔢 Counts

Type numbers before motions/operators to repeat them:

- `5j` - Move down 5 lines
- `10w` - Move forward 10 words
- `3dw` or `d3w` - Delete 3 words. Counts before and after the operator multiply: `2d3w` deletes 6
- `2dd`, `4yy`, `2cc` - Delete, yank or change that many lines, from the current one down

Differences from vim:

- A line is a row on screen, so a wrapped line counts once for each of its rows
- `d$`, `dG` and `dgg`, also with `c` and `y`, ignore a count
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

`f`, `t`, and `/` commands open HyprVim's built-in prompt in the configured terminal from `applications.terminal`, or in Quickshell with `prompt.frontend = "quickshell"` (see [Configuration](01_Configuration.md#prompt)).

| Key           | Description                       |
| ------------- | --------------------------------- |
| `SLASH`       | Search forward (/)                |
| `SHIFT+SLASH` | Search backward (?)               |
| `SHIFT+8`     | Search selected word forward (\*) |
| `SHIFT+3`     | Search selected word backward     |
| `F`           | Find forward (f)                  |
| `SHIFT+F`     | Find backward (F)                 |
| `T`           | Find till forward (t)             |
| `SHIFT+T`     | Find till backward (T)            |
| `N`           | Find next match (n)               |
| `SHIFT+N`     | Find previous match (N)           |
| `SEMICOLON`   | Repeat find in same direction (;) |
| `COMMA`       | Repeat find in opposite direction |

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
