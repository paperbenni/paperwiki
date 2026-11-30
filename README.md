# paperwiki

A small, plain-folder markdown wiki for Neovim, built on
[fzf-lua](https://github.com/ibhagwan/fzf-lua).

No database and no proprietary format: notes are ordinary markdown files under
one directory.

## Features

- **Note picker** over all markdown files in the wiki.
- **Full-text search** across notes.
- **Tag list** ordered by frecency (how often and how recently you opened a tag,
  blended with how many notes use it). The picker opens immediately and streams
  the index in while it is already visible, with an async preview of the matching
  lines grouped by note.
- **Tag references picker** with aligned, colored file/line/match columns and
  the normal file preview.
- **Daily notes** with a date picker and a full diary calendar.
- **URL handling** for `http(s)://` and `file://` links, including `#L42` line
  anchors, usable from the `<CR>` mapping of your choice.

## Requirements

- Neovim 0.11 or newer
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
    ranking = {
      usage = 2.5, -- weight of log(1 + decayed usage score)
      notes = 1.0, -- weight of log(1 + number of notes containing the tag)
    },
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

paperwiki does not create global keymaps or commands. Bind the API where it
belongs in your config:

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

vim.api.nvim_create_user_command("WikiTags", function()
  require("paperwiki").tags()
end, { desc = "List wiki tags" })

vim.api.nvim_create_user_command("WikiTag", function(opts)
  require("paperwiki").tag_references(opts.args)
end, { nargs = 1, desc = "List references to a wiki tag" })

vim.api.nvim_create_user_command("Calendar", function(opts)
  require("paperwiki").calendar.open(opts.args ~= "" and opts.args or nil)
end, { nargs = "?", desc = "Diary calendar [YYYY-MM-DD]" })
```

## Tags

Inline tags are written as `#tag`. A tag must start a line or be preceded by
whitespace, may contain letters, digits, `_`, `-`, and `/`, and is ignored
inside inline code spans and fenced code blocks. Hex colors such as `#fff` are
not tags.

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

Opening a tag (by selecting it in `:WikiTag` or pressing Enter on it) records a
usage event. The tag list ranks tags by:

```text
usage_weight * log(1 + decayed usage) + notes_weight * log(1 + note count)
```

Usage decays with the configured half-life, so recent tags rise and stale
favourites fade.

The parsed index is cached (`tags.cache`). Notes are enumerated with `rg` or
`fd` on every run, so added and deleted notes are always seen, but notes whose
stat fingerprint did not change are not read again. This matters on slow
storage (e.g. Android's FUSE-backed shared storage), where reading a few
thousand notes can take several seconds. Set `tags.cache = false` to always
rebuild.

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

## License

MIT

## Tests

The headless tests use fzf-lua (set `FZF_LUA_DIR` if it is not in Neovim's
`stdpath("data")/lazy/fzf-lua`):

```sh
FZF_LUA_DIR=~/path/to/fzf-lua nvim --headless -u NONE -l tests/wiki_tags.lua
TZ=Europe/Berlin nvim --headless -u NONE -l tests/calendar.lua
```
