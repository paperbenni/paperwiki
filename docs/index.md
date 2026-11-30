---
layout: home

hero:
  name: paperwiki
  text: Your markdown wiki, in Neovim.
  tagline: Plain folders, fuzzy pickers, tags, daily notes, and a diary calendar. No database.
  actions:
    - theme: brand
      text: Get started
      link: /guide/getting-started
    - theme: alt
      text: API reference
      link: /reference/api

features:
  - title: Plain markdown
    details: One directory of ordinary .md files. No database, no proprietary format, no lock-in.
  - title: Built for Neovim
    details: fzf-lua pickers for notes and full-text search, with fast tag previews and a diary calendar.
  - title: Tags that know your habits
    details: Tags are ranked by frecency and note count. Opening a tag records usage that decays over time.
  - title: Daily notes and calendar
    details: Jump to a daily note, browse ±14 days, or use the full diary calendar with previews.
  - title: Link handling
    details: Follow http(s) and file:// links, including #L42 line anchors, from your own <CR> mapping.
  - title: Link navigation
    details: Press Tab in a note to move between inline links, wiki links, reference links, and images.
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

Then bind the pickers where you want them:

```lua
local wiki = require("paperwiki")
vim.keymap.set("n", "<leader>ww", wiki.quick_switch)
vim.keymap.set("n", "<leader>ws", wiki.search)
vim.keymap.set("n", "<leader>wq", wiki.tags)
```

Read the [getting started guide](./guide/getting-started.md) for requirements,
commands, and a first note.

## Built-in help

The same documentation is available offline from Neovim:

```vim
:help paperwiki
```
