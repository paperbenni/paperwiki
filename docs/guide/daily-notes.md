# Daily notes

Daily notes are ordinary markdown files:

```text
~/wiki/diary/YYYY-MM-DD.md
```

The directory and picker range are configurable.

To share daily notes with Obsidian's Daily notes plugin, set `daily.dir` to
the plugin's folder and use the `YYYY-MM-DD` date format in both. See
[Obsidian compatibility](./obsidian.md).

## Open a daily note

Use `:PaperWiki daily [date]`, or call:

```lua
require("paperwiki").open_daily("2026-01-31")
require("paperwiki").open_daily() -- today
```

The directory is created if needed. Invalid dates are rejected with a warning
and return `false`.

`daily_path(date)` returns the path without opening it:

```lua
require("paperwiki").daily_path("2026-01-31")
-- ~/wiki/diary/2026-01-31.md
```

`daily_dates()` returns existing dates, sorted:

```lua
require("paperwiki").daily_dates()
-- { "2026-01-30", "2026-01-31", ... }
```

## Daily picker

Run `:PaperWiki dailies`, or call:

```lua
require("paperwiki").dailies()
```

Shows ±`daily.range` days around today. Existing notes are marked, and the
preview shows the note or a "create it" hint.

| Key | Action |
| --- | --- |
| `<CR>` | Open or create the note |
| `Ctrl-g` | Open the calendar at that date |

## Calendar

For the full diary view, see [Calendar](./calendar.md).
