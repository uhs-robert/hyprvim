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
- A register typed before `v` or `V` counts for the edit that ends VISUAL, so `"avjd` deletes into `"a`, and `"avep` pastes from it. Vim forgets it

**Note:** Registers are stored in tmpfs and cleared on reboot.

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
