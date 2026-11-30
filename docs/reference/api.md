# API

All functions are available from the main module:

```lua
local wiki = require("paperwiki")
```

## Setup

### `wiki.setup(opts)`

Configure paperwiki. Nested tables are merged into the active configuration;
later calls only change the values you pass. See
[Configuration](../guide/configuration.md).

## Notes and search

| Function | Description |
| --- | --- |
| `wiki.quick_switch()` | Open the note picker. |
| `wiki.search()` | Full-text search across markdown notes. |

## Tags

| Function | Description |
| --- | --- |
| `wiki.tags()` | Open the tag picker. |
| `wiki.tag_references(tag)` | Show occurrences of a tag. |
| `wiki.tag_at_cursor()` | Return the tag under the cursor, or `nil`. |

## Daily notes

| Function | Description |
| --- | --- |
| `wiki.open_daily(date?)` | Open or create a daily note. Defaults to today; invalid dates return `false`. |
| `wiki.daily_path(date)` | Return the path of a daily note. |
| `wiki.daily_dates()` | Return existing daily dates, sorted. |
| `wiki.dailies()` | Open the daily note picker. |

## Calendar

| Function | Description |
| --- | --- |
| `wiki.calendar.open(date?)` | Open the diary calendar. Defaults to today. |

## Links

| Function | Description |
| --- | --- |
| `wiki.url_at_cursor()` | Return the supported URL under the cursor, or `nil`. |
| `wiki.open_url(url)` | Open an `http(s)://` or `file://` URL. |
| `wiki.open_file_url(url)` | Open a `file://` URL as a buffer with line anchors. |
| `wiki.open_url_at_cursor()` | Handle the URL under the cursor; returns `true` when handled. |

## Link navigation

| Function | Description |
| --- | --- |
| `wiki.next_link()` | Move to the next link or tag in the buffer. |
| `wiki.prev_link()` | Move to the previous link or tag in the buffer. |

## Markdown lists

| Function | Description |
| --- | --- |
| `wiki.toggle_list_item(line1?, line2?)` | Toggle checkboxes on the current line or a range. |

## Commands

`setup()` registers a single `:PaperWiki` command with these subcommands:

| Command | Function |
| --- | --- |
| `:PaperWiki` / `:PaperWiki notes` | `wiki.quick_switch()` |
| `:PaperWiki search` | `wiki.search()` |
| `:PaperWiki tags` | `wiki.tags()` |
| `:PaperWiki tag [tag]` | `wiki.tag_references(tag)` (tag under the cursor when omitted) |
| `:PaperWiki dailies` | `wiki.dailies()` |
| `:PaperWiki daily [date]` | `wiki.open_daily(date)` (today when omitted) |
| `:PaperWiki calendar [date]` | `wiki.calendar.open(date)` (today when omitted) |
| `:PaperWiki toggle` | `wiki.toggle_list_item(line1, line2)` |
| `:PaperWiki help` | Opens `:help paperwiki-commands`. |

Subcommand completion is provided.

## Return values

Picker functions schedule fzf-lua and do not return meaningful values.
`tag_at_cursor()` and `url_at_cursor()` return a string or `nil`.
`open_url_at_cursor()` returns a boolean. `next_link()`, `prev_link()`, and
`toggle_list_item()` return whether anything changed or moved.
