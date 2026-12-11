# paperwiki

[![Tests](https://github.com/paperbenni/paperwiki/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/paperbenni/paperwiki/actions/workflows/test.yml)

A small, plain-folder markdown wiki for Neovim, built on
[fzf-lua](https://github.com/ibhagwan/fzf-lua). Use it with an existing
Obsidian vault: the same plain markdown files, no import step.

No database and no proprietary format: notes are ordinary markdown files under
one directory.

## Features

- **Obsidian-compatible vault**: use the same plain markdown files, inline
  tags, YAML tags, and wiki links in Obsidian and Neovim. No import or
  conversion.
- **Fast on large wikis and slow devices**: an incremental tag cache, an async
  tag index, and bounded previews keep huge vaults, slow storage, and Termux
  usable.
- **Note picker** over all markdown files in the wiki.
- **Full-text search** across notes.
- **Tag list** ordered by frecency (how often and how recently you opened a tag),
  with note count breaking ties. The picker opens immediately while the
  index is built asynchronously, with an async preview of the matching lines
  grouped by note.
- **Tag references picker** with aligned, colored file/line/match columns and
  the normal file preview.
- **Daily notes** with a date picker and a full diary calendar.
- **URL handling** for `http(s)://` and `file://` links, including `#L42` line
  anchors, usable from the `<CR>` mapping of your choice.
- **Link and tag navigation**: `<Tab>` / `<S-Tab>` cycle through links and tags in a wiki note.
- **A `:PaperWiki` command** with subcommands for every picker and action,
  usable without any keymaps.

## Documentation

- Website: <https://paperbenni.xyz/paperwiki/>
- Neovim: `:help paperwiki` (API, configuration, and every picker binding)

## Requirements

- Neovim 0.12 or newer
- [fzf-lua](https://github.com/ibhagwan/fzf-lua)
- `rg` or `fd` for tag indexing (`rg` is preferred)
- `rg` or `grep` for fzf-lua's full-text search

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "paperbenni/paperwiki",
  dependencies = { "ibhagwan/fzf-lua" },
  opts = {
    wiki_root = "~/wiki",
  },
}
```

`opts` is passed to `require("paperwiki").setup()`. You can also call setup
yourself:

```lua
require("paperwiki").setup({ wiki_root = "~/notes" })
```

## Configuration

```lua
require("paperwiki").setup({
  wiki_root = "~/wiki", -- expanded; no trailing slash needed

  daily = {
    dir = "diary", -- wiki_root/diary/YYYY-MM-DD.md
    range = 14,    -- the daily picker shows ±14 days
  },

  tags = {
    -- Persist the parsed index between runs; only changed notes are re-read.
    cache = true,
    -- Defaults to stdpath("cache") .. "/paperwiki/tags-<root hash>.json"
    cache_path = nil,
    -- Defaults to stdpath("state") .. "/paperwiki-tags.json"
    usage_path = nil,
    -- Frecency halving time. Scores are recorded when you open a tag.
    half_life_days = 14,
    preview = {
      context = 2,
      max_files = 25,
      max_matches = 40,
      max_per_file = 5,
      max_bytes = 2 * 1024 * 1024,
      max_line = 400,
    },
  },
})
```

## Keymaps and commands

paperwiki installs two buffer-local mappings: in a markdown buffer under
`wiki_root`, normal-mode `<Tab>` and `<S-Tab>` move to the next or previous
link/tag.

All other features are exposed through a single `:PaperWiki` command, so no
picker keymaps are installed. Run `:PaperWiki help` for this list, or use:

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
| `:PaperWiki help` | Open the `paperwiki-commands` help section. |

The command is registered by `setup()`. Bind the underlying functions where
they belong in your configuration:

```lua
vim.keymap.set("n", "<leader>ww", function() require("paperwiki").quick_switch() end)
vim.keymap.set("n", "<leader>ws", function() require("paperwiki").search() end)
vim.keymap.set("n", "<leader>wt", function() require("paperwiki").dailies() end)
vim.keymap.set("n", "<leader>wq", function() require("paperwiki").tags() end)
vim.keymap.set("n", "<leader>wc", function() require("paperwiki").calendar.open() end)

-- Toggle a markdown checkbox (normal: current line, visual: selection).
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "markdown", "vimwiki" },
  callback = function(args)
    vim.keymap.set({ "n", "v" }, "<C-Space>", function()
      local visual = vim.fn.mode():find("^[vV\22]") ~= nil
      require("paperwiki").toggle_list_item(
        visual and vim.fn.line("v") or nil,
        visual and vim.fn.line(".") or nil
      )
    end, { buffer = args.buf, desc = "Toggle list item" })
  end,
})
```

## Tags

Inline tags are written as `#tag`. A tag must start a line or be preceded by
whitespace, may contain letters, digits, `_`, `-`, and `/`, and is ignored
inside inline code spans, fenced code blocks, indented code blocks, and HTML
comments. Hex colors such as `#fff` are not tags. Tag names are matched
case-insensitively, including non-ASCII names.

Frontmatter tags are supported too:

```yaml
---
tags: [project, reading]
# or:
tags:
  - project
  - reading
---
```

An unquoted `#value` in YAML is a comment and is not treated as a tag.

Opening a tag (by selecting it in `:PaperWiki tag` or pressing Enter on it)
records a usage event. The tag list ranks tags by decayed usage. Note count
breaks ties, then most recent use, then tag name.

Usage decays with the configured half-life, so recent tags rise and stale
favourites fade.

The parsed index is cached (`tags.cache`). Notes are enumerated with `rg` or
`fd` on every run, so added and deleted notes are always seen, but notes whose
stat fingerprint did not change are not read again. This matters on slow
storage (e.g. Android's FUSE-backed shared storage), where reading a few
thousand notes can take several seconds. Set `tags.cache = false` to always
rebuild.

## Link navigation

In markdown files inside the wiki, `<Tab>` and `<S-Tab>` in normal mode cycle
forward and backward through links and tags, wrapping at the ends of the
buffer. They understand inline links, wiki links, reference links, autolinks,
bare URLs, tags, and images, and skip frontmatter, inline code, fenced and
indented code blocks, HTML comments, and link reference definitions.

```lua
require("paperwiki").next_link()
require("paperwiki").prev_link()
```

## API

```lua
local wiki = require("paperwiki")

wiki.quick_switch()
wiki.search()
wiki.dailies()
wiki.tags()
wiki.tag_references("tag")
wiki.tag_at_cursor()

wiki.daily_path("2026-01-31")
wiki.daily_dates()
wiki.open_daily("2026-01-31")

wiki.calendar.open("2026-01-31")
wiki.calendar.open() -- today

wiki.url_at_cursor()
wiki.open_url(url)
wiki.open_file_url(url)
wiki.open_url_at_cursor()

wiki.next_link()
wiki.prev_link()

wiki.toggle_list_item() -- current line
wiki.toggle_list_item(line1, line2) -- visual range
```

## Optional: mkdnflow

If you use [mkdnflow.nvim](https://github.com/jakewvincent/mkdnflow.nvim) for
wiki links, paperwiki's link and tag handling can be composed with it:

```lua
on_attach = function(bufnr)
  local links = require("mkdnflow").links
  local wiki = require("paperwiki")
  vim.keymap.set("n", "<CR>", function()
    if wiki.open_url_at_cursor() then
      return
    end
    local tag = wiki.tag_at_cursor()
    if tag then
      wiki.tag_references(tag)
    elseif links.getLinkUnderCursor() then
      vim.cmd("MkdnFollowLink")
    else
      vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<CR>", true, false, true), "n", false)
    end
  end, { buffer = bufnr, desc = "Follow URL/tag/link (or default <CR>)" })
end
```

Disable mkdnflow's own `<Tab>`/`<S-Tab>` next/previous-link mappings in its
`setup()`:

```lua
mappings = {
  MkdnNextLink = false,
  MkdnPrevLink = false,
}
```

mkdnflow maps normal-mode `<Tab>` to its next-link jump by default, attaching
on `FileType` after paperwiki; its search does not recognize bare URLs or
`#tags`, so a note with only those would appear to have no Tab navigation.
Disabling its mappings leaves paperwiki as the single owner of `<Tab>`.

## Development

```sh
just install      # copy lua/ and doc/ into lazy.nvim's paperwiki clone
just test         # run all headless tests
just bench        # run the synthetic performance benchmark
just check        # stylua --check
just docs         # VitePress dev server
just docs-build   # build the docs site
```

`just install` writes into lazy.nvim's managed clone and regenerates help
tags. It is meant for local development: `:Lazy update paperwiki` overwrites
those files with the pinned commit. Set `PAPERWIKI_LAZY_DIR` if the plugin is
installed somewhere else.

## License

MIT

## Tests

The headless tests use fzf-lua (set `FZF_LUA_DIR` if it is not in Neovim's
`stdpath("data")/lazy/fzf-lua`). CI runs the same suite on Neovim 0.12 and
stable:

```sh
FZF_LUA_DIR=~/path/to/fzf-lua nvim --headless -u NONE -l tests/wiki_tags.lua
TZ=Europe/Berlin nvim --headless -u NONE -l tests/calendar.lua
nvim --headless -u NONE -l tests/commands.lua
```
