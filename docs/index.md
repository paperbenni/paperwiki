---
layout: home

hero:
  name: paperwiki
  text: Your Obsidian vault, at Neovim speed.
  tagline: Use the same markdown files in both editors. Built for huge vaults, slow storage, and Termux.
  actions:
    - theme: brand
      text: Get started
      link: /guide/getting-started
    - theme: alt
      text: Obsidian setup
      link: /guide/obsidian
    - theme: alt
      text: API reference
      link: /reference/api

features:
  - title: Works with Obsidian
    details: Point wiki_root at your vault. The same .md files and tags work in both editors, and Obsidian [[wiki links]] are recognized for navigation. No import or conversion.
  - title: Fast on huge vaults
    details: No startup scan. Tag lists open while a cached incremental index builds in small slices, previews are bounded, and slow storage like Termux stays usable.
  - title: Built for Neovim
    details: fzf-lua pickers for notes and full-text search, with a diary calendar and no database.
  - title: Tags that know your habits
    details: Tags are ranked by frecency, with note count breaking ties. Opening a tag records usage that decays over time.
  - title: Daily notes and calendar
    details: Jump to a daily note, browse ±14 days, or use the full diary calendar with previews.
  - title: Links that work
    details: Follow http(s) and file:// links with #L42 anchors from your <CR> mapping, and Tab through inline, wiki, reference, and image links.
---

## Quick start

```lua
{
  "paperbenni/paperwiki",
  dependencies = { "ibhagwan/fzf-lua" },
  opts = {
    wiki_root = "~/wiki",
  },
}
```

Already have an Obsidian vault? Use its path for `wiki_root`; nothing is
imported or rewritten. See [Obsidian compatibility](./guide/obsidian.md).

Every picker is available as a command:

```vim
:PaperWiki notes
:PaperWiki search
:PaperWiki tags
```

Prefer keymaps? Bind the API where you want it:

```lua
local wiki = require("paperwiki")
vim.keymap.set("n", "<leader>ww", wiki.quick_switch)
vim.keymap.set("n", "<leader>ws", wiki.search)
vim.keymap.set("n", "<leader>wq", wiki.tags)
```

Read the [getting started guide](./guide/getting-started.md) for requirements,
commands, and a first note. Large vault? See
[Performance and large vaults](./guide/performance.md).

## Built-in help

The same documentation is available offline from Neovim:

```vim
:help paperwiki
```
