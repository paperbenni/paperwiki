# Getting started

paperwiki turns a directory of markdown files into a wiki. It does not create
or manage the notes themselves; you keep writing plain `.md` files. The
directory can be an existing Obsidian vault, with no import or conversion.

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

If you already have an Obsidian vault, use its path for `wiki_root`. The same
files stay usable in Obsidian. See
[Obsidian compatibility](./obsidian.md) for tags, wiki links, and daily-note
setup.

## Create a note

Create `~/wiki/hello.md`:

```markdown
# Hello

This is a note with a #demo tag and a [link](https://example.com).
```

Open it in Neovim. If the buffer is markdown and its path is inside
`wiki_root`, normal-mode `<Tab>` moves the cursor to the next link.

## Commands and keymaps

`setup()` registers a single `:PaperWiki` command, so every picker and action
is available without a keymap. The only mapping paperwiki installs itself is
the buffer-local `<Tab>` link mapping.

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

You can also bind the API functions in your config:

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

## Next steps

- [Obsidian compatibility](./obsidian.md)
- [Performance and large vaults](./performance.md)
- [Configuration](./configuration.md)
- [Notes and search](./notes.md)
- [Tags](./tags.md)
- [Daily notes](./daily-notes.md) and [Calendar](./calendar.md)
- [Links and navigation](./links.md)
- [API reference](../reference/api.md)

The full manual is also available as `:help paperwiki`.
