## 📌 Marks

Marks allow you to save and jump to specific locations across workspaces and monitors.

### Mark Management

| Key                | Description                                    |
| ------------------ | ---------------------------------------------- |
| `m<letter>`        | Save current position (e.g., `ma`, `mb`, `m1`) |
| `'<letter>`        | Jump to a mark and stay in HyprVim             |
| `` `<letter> ``    | Jump to a mark and exit HyprVim                |
| `''` or ``` `` ``` | Jump to the last focused window                |
| `gm`               | List all saved marks                           |
| `dm<letter>`       | Delete mark (e.g., `dma`)                      |
| `dm` + `DELETE`    | Clear all marks                                |

Only a jump exits HyprVim: after `` ` ``, `ESC`, an unknown key, a mark that is not set or whose window is closed, and a second `` ` `` with no other window leave you in the mode you came from.

The jump menu (`'` or `` ` ``) also has:

| Key | Description   |
| --- | ------------- |
| `=` | Set a mark    |
| `-` | Delete a mark |

### Supported Marks

- `a-z` - Lowercase letter marks
- `A-Z` - Uppercase letter marks
- `0-9` - Number marks

**Example workflow:**

```text
ma          - Set mark 'a' at current location
(navigate elsewhere, switch workspaces)
`a          - Jump back to mark 'a'
gm          - List all marks
dma         - Delete mark 'a'
```

> [!NOTE]
> Marks are stored in tmpfs and cleared on reboot.

## 📋 Registers

Registers provide vim-like multi-clipboard management for storing and retrieving text.

### Using Registers

| Key    | Description                         |
| ------ | ----------------------------------- |
| `"ayy` | Yank current line to register **a** |
| `"add` | Delete line to register **a**       |
| `"ap`  | Paste from register **a**           |

Prefix any yank, delete, or paste operation with `"<register>`:

### Special Registers

| Register | Name         | Description                                                                         |
| -------- | ------------ | ----------------------------------------------------------------------------------- |
| `""`     | Unnamed      | Default register, syncs with system clipboard                                       |
| `"0`     | Yank         | Last yanked text, preserved during deletes                                          |
| `"_`     | Black Hole   | Delete without affecting clipboard                                                  |
| `"/`     | Search       | Last search term (read-only)                                                        |
| `"a-z`   | Named        | User-defined storage registers                                                      |
| `"1-9`   | Numbered     | Deletes of whole lines or several lines, newest in 1 (back-to-back repeats skipped) |
| `"-`     | Small Delete | Last delete within a line, such as `x`, `dw` or `dfx`, without a register           |

### Register Workflow Example

```text
yy          -- Yank line to unnamed ("") and yank (0) registers
dd          -- Delete line to unnamed (""), register 0 still has yank
"0p         -- Paste the yanked line (not the deleted one)
"ayy        -- Yank another line to register a
"_dd        -- Delete line without overwriting clipboard
"ap         -- Paste from register a
dw          -- Delete a word to unnamed ("") and small delete (-), register 1 still has the line from dd
"1p         -- Paste that line
```

`d` and `c` on whole lines fill `"1`, also when you name a register, so `"add` fills both `"a` and `"1`. You can also yank or delete into `"-` yourself. Unlike in Vim, in some apps `x`, `X` or `dw` can take a line break. That text then goes to `"1` instead of `"-`.

`p` over a selection saves the text it replaces in the same way: in `""` and in `"-` or `"1`, never in the register you name for the paste. `P` over a selection changes no register. See [VISUAL mode](03_Modes.md#in-visual-mode) for the details.

Two more differences from Vim:

- A delete with nothing to cut, such as `dd` on an empty line or `x` behind the last character, saves the text that was on the clipboard before
- A register typed before `v` or `V` counts for the edit that ends VISUAL, so `"avjd` deletes into `"a`, and `"avep` pastes from it. Vim forgets it. A [cancelled](02_Basics.md#-cancelling-a-command) menu in VISUAL drops it, as in `"avgz`

**Note:** Registers are stored in tmpfs and cleared on reboot.

## 🎁 Surround

Put text between brackets, quotes or tags, or in a function call, as the [vim-surround](https://github.com/tpope/vim-surround) plugin does. Type the key, then the delimiter.

| Key                  | Mode             | What goes between the delimiters                                 |
| -------------------- | ---------------- | ---------------------------------------------------------------- |
| `ysiw`, `ysaw`, `gs` | NORMAL           | The word under the cursor, with a count more words               |
| `ysw`, `yse`         | NORMAL           | From the cursor to the end of the word, with a count more words  |
| `ys$`                | NORMAL           | From the cursor to the end of the line                           |
| `yss`                | NORMAL           | The line without the blanks at its ends, with a count more lines |
| `S`, `gs`            | VISUAL           | The selection                                                    |
| `S`, `gs`            | Line-wise visual | The lines, with the delimiters on lines of their own             |

| Delimiter                             | Result for `word`                                                                                      |
| ------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| `)` or `b`, `]` or `r`, `}` or `B`    | `(word)`, `[word]`, `{word}`                                                                           |
| `(`, `[`, `{`                         | `( word )`, `[ word ]`, `{ word }`                                                                     |
| `>` or `a`                            | `<word>`                                                                                               |
| A quote, other punctuation or a digit | The same on both sides: `"word"`, `*word*`                                                             |
| `t` or `<`                            | Asks for a tag in a popup: `div class="x"` gives `<div class="x">word</div>`, `br/` gives `<br />word` |
| `f`, `F`                              | Asks for a function name in a popup: `print` gives `print(word)`, or `print( word )` with `F`          |

```text
ysiw)       - (word)
yss"        - "the whole line"
ys2wb       - (two words)
veS]        - [word]
ysiw<em>    - <em>word</em>
VSt div     - <div> above the line and </div> below it, the line indented by a tab
```

`RETURN` or `>` ends the tag. As in the plugin, a `>` ends it also inside a quoted attribute. Only `RETURN` ends a function name, and a `(` typed at its end is not doubled.

`ESC`, or a letter that is no delimiter, cancels and leaves the text as it is. So does an empty tag or function name, or a key with nothing selected and no text found. All of them end in NORMAL. One undo takes a surround back, and the registers stay as they are.

Differences from Vim and the plugin:

- `gs` is HyprVim's own. In Vim's NORMAL it sleeps for a second, and the plugin does not have it
- `ys` takes only the motions in the table. `b`, `0`, `f`, `t`, paragraphs and the others are left out, and so are `yS` and `gS`. The plugin's `ds` and `cs`, which delete and change delimiters, are not there either
- `S` and `gs` in VISUAL do nothing before you move, like `D` and `p`. In Vim the character under the cursor is selected then
- The cursor ends on the opening delimiter only when the text is on one line. After text over several lines, and after text with Hebrew, Arabic, Hindi or a related script, it is behind the closing one
- In Firefox the cursor stops one character further right for each row that wrapped text on one line goes on to
- The text is pasted back as plain text, so bold, links and other formatting of it are lost
- The plugin's `l`, `T`, `p` and `s`, and a space before the delimiter, do nothing here. Blanks typed at the end of a function name are dropped. `\` and `:` go on both sides like other punctuation, while the plugin asks for a LaTeX environment or puts a `:` only in front
- `ys` also leaves blanks at the start of the text outside, as `yss` does. The plugin does that only at the end. `S` keeps all blanks inside, and in LibreOffice Writer and Qt apps `w` and `e` select the blank after the word too
- In line-wise visual mode the lines are indented by a tab. The plugin follows Vim's indent settings, of which a tab is the default
- `ys` does nothing when the text has Hebrew or Arabic in it and blanks at its end
- A line is a row on screen, so `yss` and line-wise visual mode take a row of wrapped text
- If the last of the lines is empty it stays below the closing delimiter. In the plugin that takes its place

How it works, and what follows from that:

- HyprVim copies the text and pastes it back with the delimiters. Keys typed meanwhile are ignored. That is about 0.2 seconds, 0.4 when nothing is selected, and longer on a busy machine. `ESC` before the paste cancels it
- Your clipboard is back 0.2 seconds after the paste, text and images alike. Copied files come back only as their paths, and text only without its formatting. A `p`, or another surround, typed in that time waits for it. So does a command such as `dd`, `x` or `D` that is typed just as the clipboard comes back. Keys typed right after it are ignored. `ESC` does not cancel it, but it ends in NORMAL then, also after `cc`
- If the app does not hand over the whole text within 0.3 seconds, or you go to another window, the text stays as it is. An app that answers later still puts the selected text on the clipboard, in place of what you had there
- An app that hangs for more than 0.1 seconds right at the paste can put the text next to the old one, or paste what was on your clipboard before. If another program copies something at that very moment, the app can paste that instead. One undo brings the text back
- When you type a tag or a function name for a selection, the popup has the focus. If the app drops or changes the selection then, nothing changes. If another window has the focus once the popup closes, nothing changes either, and vim mode ends, so that your typing reaches that window. What you copied there stays on the clipboard
- In a terminal, and in the text fields of a file explorer, nothing happens
- In a field for one line, line-wise visual mode still adds line breaks, which the app can drop or show

## ✏️ Edit Text in Vim/Nvim

Sometimes the Vim-mode layer just doesn't cut it, for when you need macros and the full power of Vim.

Select any text and then activate this keybind to send the text to Vim/Nvim. From there, make your edits. Save and close to paste back. With nothing selected the editor opens empty, and saving pastes at the cursor.

| Key                | Description                               |
| ------------------ | ----------------------------------------- |
| `leader + N`, `gn` | Open editor with selection in NORMAL mode |
| `leader + I`, `gi` | Open editor with selection in INSERT mode |

The keys work in NORMAL, VISUAL and line-wise visual mode, and return to NORMAL.

`gn` and `gi` differ from Vim, in NORMAL and VISUAL:

- In Vim `gn` searches forward and selects the match, and in VISUAL it extends the selection to the next one. In HyprVim it opens the editor
- In Vim `gi` inserts where INSERT mode was last left. In HyprVim it opens the editor in INSERT mode

### Opening Full Vim/Neovim

Opens Vim/Nvim in a floating window. How it works:

- Automatically grabs selected text. With nothing selected the file is empty, also in editors that copy the current line then
- Edit with full Vim features and your personal config
- On save (`:w`), pastes the content back into the window you came from. Quitting without a save changes nothing
- If the text cannot be pasted back, as when that window has closed by then or the clipboard cannot be saved, a notification names the file that holds your text
- When the selection is read from NORMAL or VISUAL outside a terminal, keys typed meanwhile are ignored, and `ESC` then cancels. In a terminal, and with a bind of your own outside those modes, your keys go on to the app
- If the app hands over only a part of the selection, no editor opens
- A terminal cannot replace its selection, so the text is pasted at the cursor
- Perfect for complex form fields, multi-line edits, syntax highlighting, or writing a GitHub wiki in markdown

### Configuration

```lua
require("lua/plugins/hyprvim").setup({
  applications = {
    editor = "nvim", -- or "vim"
  },
})
```

### Flags

You can manually invoke this script (`scripts/vim-open-editor`) outside of HyprVim.

- `--ext <ext>` - Set the file extension of the scratch file (enables syntax highlighting)
- `--copy-selected` - Start with the currently selected text. It is copied with `CTRL+C`, or `CTRL+SHIFT+C` in a [terminal](01_Configuration.md#terminal_classes). An editor that copies the current line with nothing selected, as VS Code does, gives that line here, while the keys open an empty file
- `--insert-mode` - Start the editor in INSERT mode instead of NORMAL mode
- `--terminal` - Treat the focused window as a terminal. Only needed for one that HyprVim does not recognize by itself, as the script does not read your `terminal_classes`

<!-- Page Nav -->
<div align=right><a href="05_WhichKey.md"><i><b>>> Next: Go to WhichKey</b></i></a></div>
<!-- Page Nav -->
