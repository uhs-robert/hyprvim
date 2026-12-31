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

Select any text and then activate this keybind to send the text to Vim/Nvim. From there, make your edits. Save and close to paste back.

| Key                                  | Description                               |
| ------------------------------------ | ----------------------------------------- |
| `leader + N`, or `gn` in visual mode | Open editor with selection in NORMAL mode |
| `leader + I`, or `gi` in visual mode | Open editor with selection in INSERT mode |

### Opening Full Vim/Neovim

Opens Vim/Nvim in a floating window. How it works:

- Automatically grabs selected text (if any), opens in NORMAL mode
- Edit with full Vim features and your personal config
- On save (`:w`), pastes content back to the focused window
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
- `--copy-selected` - Start with the currently selected text
- `--insert-mode` - Start the editor in INSERT mode instead of NORMAL mode

<!-- Page Nav -->
<div align=right><a href="05_WhichKey.md"><i><b>>> Next: Go to WhichKey</b></i></a></div>
<!-- Page Nav -->
