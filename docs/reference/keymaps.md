# Keymaps and commands

paperwiki installs two keymaps by default: normal-mode `<Tab>` and `<S-Tab>`
in markdown buffers inside `wiki_root` move through links and tags. A single `:PaperWiki`
command covers every picker and action, so no other mappings are required.

## Built-in

| Context | Key | Action |
| --- | --- | --- |
| Wiki markdown, normal mode | `<Tab>` | Next link or tag |
| Wiki markdown, normal mode | `<S-Tab>` | Previous link or tag |

Both mappings are buffer-local and only apply to files under `wiki_root`.

## Suggested bindings

```lua
local wiki = require("paperwiki")

vim.keymap.set("n", "<leader>ww", wiki.quick_switch, { desc = "Open note" })
vim.keymap.set("n", "<leader>ws", wiki.search, { desc = "Search wiki" })
vim.keymap.set("n", "<leader>wt", wiki.dailies, { desc = "Daily notes" })
vim.keymap.set("n", "<leader>wq", wiki.tags, { desc = "Tags" })
vim.keymap.set("n", "<leader>wc", function()
  wiki.calendar.open()
end, { desc = "Calendar" })
```

## The `:PaperWiki` command

The command is registered by `setup()`. Run `:PaperWiki help` to open the
`paperwiki-commands` help section, or use:

| Command | Description |
| --- | --- |
| `:PaperWiki` | Pick a note (same as `:PaperWiki notes`). |
| `:PaperWiki notes` | Pick a note from the wiki. |
| `:PaperWiki search` | Search the text of all notes. |
| `:PaperWiki tags` | Pick a tag, ordered by frecency. |
| `:PaperWiki tag [tag]` | List references to a tag; with no argument, uses the tag under the cursor. |
| `:PaperWiki dailies` | Pick a daily note. |
| `:PaperWiki daily [date]` | Open or create a daily note; defaults to today. |
| `:PaperWiki calendar [date]` | Open the diary calendar. |
| `:PaperWiki toggle` | Toggle markdown checkboxes on the current line or a visual range. |
| `:PaperWiki help` | Open `:help paperwiki-commands`. |

## Picker actions

### Tag references

| Key | Action |
| --- | --- |
| `<CR>` | Open the note at the match |
| `Ctrl-s` | Open in a split |
| `Ctrl-v` | Open in a vertical split |
| `Ctrl-t` | Open in a tab |

### Daily picker

| Key | Action |
| --- | --- |
| `<CR>` | Open or create the daily note |
| `Ctrl-g` | Open the calendar at that date |

### Calendar

See [Calendar](../guide/calendar.md) for the full binding list.
