# Getting started

paperwiki turns a directory of markdown files into a wiki. It does not create
or manage the notes themselves; you keep writing plain `.md` files.

## Requirements

- Neovim 0.11 or newer
- [fzf-lua](https://github.com/ibhagwan/fzf-lua)
- `ripgrep` or `grep`, and optionally `fd`, as used by fzf-lua

## Install

With lazy.nvim:

```lua
{
  "paperbenni/paperwiki",
  dependencies = { "ibhagwan/fzf-lua" },
  opts = {
    wiki_root = "~/wiki",
  },
}
```

`opts` is passed to `require("paperwiki").setup()`.

For another plugin manager, put the repository on `runtimepath` and call setup
yourself:

```lua
require("paperwiki").setup({ wiki_root = "~/wiki" })
```

## Create a note

Create `~/wiki/hello.md`:

```markdown
# Hello

This is a note with a #demo tag and a [link](https://example.com).
```

Open it in Neovim. If the buffer is markdown and its path is inside
`wiki_root`, normal-mode `<Tab>` moves the cursor to the next link.

## Bind the pickers

paperwiki does not impose global keymaps (the `<Tab>` link mapping is
buffer-local). Bind the API in your config:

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

Add commands if you prefer:

```lua
vim.api.nvim_create_user_command("WikiTags", function()
  require("paperwiki").tags()
end, { desc = "List wiki tags" })

vim.api.nvim_create_user_command("WikiTag", function(opts)
  require("paperwiki").tag_references(opts.args)
end, { nargs = 1, desc = "References to a tag" })
```

## Next steps

- [Configuration](./configuration.md)
- [Notes and search](./notes.md)
- [Tags](./tags.md)
- [Daily notes](./daily-notes.md) and [Calendar](./calendar.md)
- [Links and navigation](./links.md)
- [API reference](../reference/api.md)

The full manual is also available as `:help paperwiki`.
