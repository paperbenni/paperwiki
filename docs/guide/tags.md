# Tags

Open the tag picker with `:PaperWiki tags`, or call:

```lua
require("paperwiki").tags()
```

The picker lists tags ordered by **frecency**. How many notes carry the tag
only breaks ties. It opens immediately; the index is built asynchronously
while the picker is visible. See [Performance](./performance.md) for how the
cache keeps large vaults fast.

## Tag syntax

Inline tags are written as `#tag`:

```markdown
#project ideas for #paperwiki
```

A tag must start a line or be preceded by whitespace. The allowed characters
are letters, digits, `_`, `-`, and `/`; Unicode letters are allowed. Hex colors
such as `#fff` are not tags. Tags inside inline code spans, fenced code blocks,
indented code blocks, and HTML comments are ignored. Tag names are matched
case-insensitively, including non-ASCII names.

Frontmatter tags are also supported:

```yaml
---
tags: [project, reading]
# or:
tags:
  - project
  - reading
---
```

An unquoted `#value` in YAML is a comment, not a tag value. Quoted values such
as `"#project"` are still accepted.

These are the same inline and frontmatter tags used by Obsidian. See
[Obsidian compatibility](./obsidian.md) for the full vault setup.

## Frecency

Opening a tag records a usage event:

- selecting it in the tag picker
- pressing `<CR>` on `#tag` in a note
- running `:PaperWiki tag tag`

Usage decays with `tags.half_life_days` (14 by default). The list sorts by
decayed usage. Ties are broken by note count, then by most recent use, then
by tag name, so note count only decides between tags with identical usage.
See [Configuration](./configuration.md) for the state path.

Opening a *note* from a tag's references list also records usage, stored
per (tag, note) pair in the same state file. The references list is then
ordered by that pair's decayed frecency — notes you repeatedly open through
a tag float up — then by most recently modified note, path, and position in
the note. Mentions of a single note always stay together. Notes never
opened through the tag have no recorded usage and fall back to modification
time.

## Preview

The tag preview is built asynchronously and grouped by note:

- note count, mention count, open count, and last-used age
- most recently modified notes first
- matching lines with two lines of context by default
- line numbers and the matching tag highlighted
- limits for files, matches, and line length

## References

```lua
require("paperwiki").tag_references("project")
```

Shows every occurrence of the tag, with an aligned path, `line:column`, and
the matching line, ordered as described under [Frecency](#frecency). The
built-in file preview shows the note at the match.

Picker actions:

| Key | Action |
| --- | --- |
| `<CR>` | Open at the match |
| `Ctrl-s` | Open in a split |
| `Ctrl-v` | Open in a vertical split |
| `Ctrl-t` | Open in a tab |

## Tag under the cursor

```lua
local tag = require("paperwiki").tag_at_cursor()
```

Returns the tag under the cursor, or `nil`. This is useful in a custom `<CR>`
mapping, for example together with
[mkdnflow](./mkdnflow.md).
