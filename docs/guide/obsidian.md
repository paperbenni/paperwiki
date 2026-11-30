# Obsidian compatibility

paperwiki can use an existing Obsidian vault directly. It reads and writes the
same ordinary `.md` files in place; there is no import step, conversion, or
database. Point `wiki_root` at the vault:

```lua
require("paperwiki").setup({
  wiki_root = "~/Documents/MyVault",
})
```

Anything paperwiki changes is a normal edit to a normal markdown file, so the
vault stays usable in Obsidian. paperwiki keeps its own cache and tag usage
state in Neovim's `stdpath("cache")` and `stdpath("state")`, not in the vault.

## What carries over

| Obsidian feature | paperwiki behavior |
| --- | --- |
| Notes in nested folders | Indexed recursively as `**/*.md`. |
| Inline `#tag` tags | Indexed, including nested tags such as `#project/paperwiki`. |
| YAML `tags:` frontmatter | Indexed in both `tags: [a, b]` and list form. |
| `[[Wiki links]]` | Recognized by `<Tab>` link navigation. |
| Daily notes in a folder | Supported when the folder and date format match. |
| `.obsidian/` configuration | Ignored because hidden directories are skipped. |
| Attachments and non-markdown files | Left alone; paperwiki indexes only `.md` files. |

## Tags

paperwiki understands the inline and frontmatter tags Obsidian already uses:

```markdown
#project ideas for #paperwiki
```

```yaml
---
tags: [project, reading]
# or:
tags:
  - project
  - reading
---
```

Tags inside inline code, fenced and indented code blocks, and HTML comments are
ignored, and hex colors such as `#fff` are not treated as tags. Frontmatter
`tags:` values are indexed; an unquoted `#value` is a YAML comment. See
[Tags](./tags.md) for the exact syntax rules.

## Wiki links

Obsidian-style `[[note]]`, `[[note|alias]]`, and `[[note#heading]]` links are
recognized when cycling through links with `<Tab>`. paperwiki does not resolve
link targets itself; to follow wiki-note links with `<CR>`, use
[mkdnflow](./mkdnflow.md) or your own mapping. URL links can be followed with
`require("paperwiki").open_url_at_cursor()`. See
[Links and navigation](./links.md).

## Daily notes

Obsidian's Daily notes plugin and paperwiki can share a folder. paperwiki
always expects a `YYYY-MM-DD.md` filename:

```lua
require("paperwiki").setup({
  daily = { dir = "Daily" }, -- wiki_root/Daily/YYYY-MM-DD.md
})
```

Set Obsidian's daily-note folder to the same directory and its date format to
`YYYY-MM-DD`. If your Obsidian notes use a different date format, paperwiki
will not recognize them as daily notes, but they remain ordinary notes in the
picker and tag index.

## What paperwiki does not interpret

Obsidian-only syntax is left exactly as written. paperwiki does not evaluate
Dataview queries, render callouts or embeds, resolve block references, or
parse frontmatter properties other than `tags`/`tag`. Those constructs do not
break indexing or link navigation; paperwiki simply treats them as markdown
text.

See [Performance](./performance.md) for advice on using paperwiki with a large
Obsidian vault.
