# Notes and search

paperwiki works on a directory of markdown files:

```text
~/wiki/
├── index.md
├── projects/
│   └── paperwiki.md
└── diary/
    └── 2026-01-31.md
```

The note picker scans recursively for `*.md`. The search picker runs a
full-text search over the same files.

## Note picker

Run `:PaperWiki notes`, or call:

```lua
require("paperwiki").quick_switch()
```

Bind it to `<leader>ww` or anything else. Preview is plain text without
treesitter highlighting, so typing stays responsive on large notes.

## Full-text search

Run `:PaperWiki search`, or call:

```lua
require("paperwiki").search()
```

Uses fzf-lua's live grep with `.md` filtering. Matches open in the usual
fzf-lua file actions: `<CR>`, `Ctrl-s`, `Ctrl-v`, `Ctrl-t`.

## Daily notes

Daily notes are just markdown files in `wiki_root/diary/`. See
[Daily notes](./daily-notes.md) and [Calendar](./calendar.md).
