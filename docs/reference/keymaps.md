# Keymaps and commands

paperwiki installs one keymap by default: normal-mode `<Tab>` in markdown
buffers inside `wiki_root` moves to the next link. Everything else is left to
your configuration.

## Built-in

| Context | Key | Action |
| --- | --- | --- |
| Wiki markdown, normal mode | `<Tab>` | Next link |

`<Tab>` is buffer-local and only applies to files under `wiki_root`.

To add backward navigation:

```lua
vim.keymap.set("n", "<S-Tab>", function()
  require("paperwiki").prev_link()
end, { desc = "Previous wiki link" })
```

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

## Commands

```lua
vim.api.nvim_create_user_command("WikiTags", function()
  require("paperwiki").tags()
end, { desc = "List wiki tags" })

vim.api.nvim_create_user_command("WikiTag", function(opts)
  require("paperwiki").tag_references(opts.args)
end, { nargs = 1, desc = "References to a tag" })

vim.api.nvim_create_user_command("Calendar", function(opts)
  require("paperwiki").calendar.open(opts.args ~= "" and opts.args or nil)
end, { nargs = "?", desc = "Diary calendar [YYYY-MM-DD]" })
```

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
