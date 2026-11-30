# Configuration

All options are defaults. Call `require("paperwiki").setup(opts)` to override
them; nested tables are merged into the active configuration, so later calls
only change the values you pass. To use an existing Obsidian vault, set
`wiki_root` to the vault path; the files are used in place. See
[Obsidian compatibility](./obsidian.md).

```lua
require("paperwiki").setup({
  wiki_root = "~/wiki",

  daily = {
    dir = "diary",
    range = 14,
  },

  tags = {
    cache = true,
    cache_path = nil,
    usage_path = nil,
    half_life_days = 14,
    ranking = {
      usage = 2.5,
      notes = 1.0,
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

## `wiki_root`

The directory scanned for `**/*.md` files. `~` is expanded and trailing
slashes are removed. Default: `~/wiki`.

Daily notes use `wiki_root/<daily.dir>/YYYY-MM-DD.md`.

## Daily notes

| Option | Default | Meaning |
| --- | --- | --- |
| `daily.dir` | `"diary"` | Directory for daily notes, relative to `wiki_root`. |
| `daily.range` | `14` | The daily picker shows ±N days around today. |

## Tags

| Option | Default | Meaning |
| --- | --- | --- |
| `tags.cache` | `true` | Reuse parsed notes while their stat fingerprint is unchanged. |
| `tags.cache_path` | `stdpath("cache")/paperwiki/tags-<root hash>.json` | Where the index cache lives. |
| `tags.usage_path` | `stdpath("state")/paperwiki-tags.json` | Frecency state. |
| `tags.half_life_days` | `14` | Usage score halves every N days. |
| `tags.ranking.usage` | `2.5` | Weight of `log(1 + decayed usage)`. |
| `tags.ranking.notes` | `1.0` | Weight of `log(1 + note count)`. |

### Tag preview

| Option | Default | Meaning |
| --- | --- | --- |
| `tags.preview.context` | `2` | Context lines around each match. |
| `tags.preview.max_files` | `25` | Maximum notes shown in one preview. |
| `tags.preview.max_matches` | `40` | Maximum matches across the preview. |
| `tags.preview.max_per_file` | `5` | Maximum matches shown per note. |
| `tags.preview.max_bytes` | `2 MiB` | Larger files are not previewed. |
| `tags.preview.max_line` | `400` | Long lines are clipped around the match. |

The cache is per wiki root. Notes are still enumerated on every run with
`rg` or `fd`, so added and deleted notes are always detected; only unchanged
notes are not read again. For large vaults and slow devices, leave the cache
enabled; see [Performance and large vaults](./performance.md).

Deleting the usage file resets tag history. Deleting the cache file only
forces the next index build to re-read notes.
