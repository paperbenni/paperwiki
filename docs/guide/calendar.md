# Calendar

The diary calendar is part of paperwiki; no separate calendar plugin is
required.

```lua
require("paperwiki").calendar.open()          -- today
require("paperwiki").calendar.open("2026-01-31")
```

Open it from a keymap:

```lua
vim.keymap.set("n", "<leader>wc", function()
  require("paperwiki").calendar.open()
end, { desc = "Diary calendar" })
```

And from a command:

```lua
vim.api.nvim_create_user_command("Calendar", function(opts)
  require("paperwiki").calendar.open(opts.args ~= "" and opts.args or nil)
end, { nargs = "?" })
```

## Bindings

| Binding | Action |
| --- | --- |
| `h` / `l`, `Left` / `Right` | Previous / next day |
| `k` / `j`, `Up` / `Down` | Previous / next week |
| `[` / `]` | Previous / next month |
| `{` / `}` | Previous / next year |
| `Ctrl-u` / `Ctrl-d` | Browse past / future |
| `t` | Jump to today |
| `g` | Go to a date |
| `p` / `n` | Previous / next existing daily note |
| `Ctrl-y` / `Ctrl-e` | Scroll the preview |
| `Enter` | Open or create the daily note |
| `Ctrl-s` / `Ctrl-v` / `Ctrl-t` | Split / vsplit / tab |
| `D` | Open the daily picker |
| `q` / `Esc` | Close |
| `?` | Toggle the binding help |

The calendar shows a preview of the selected note, including unsaved buffers.
It uses the daily directory from `daily.dir` and rejects invalid dates.

## Highlight groups

paperwiki defines:

- `PaperWikiCalendarToday`
- `PaperWikiCalendarNote`
- `PaperWikiCalendarSelected`

Each links to a standard highlight group by default and can be overridden in
your colorscheme.
