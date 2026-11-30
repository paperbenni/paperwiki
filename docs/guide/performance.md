# Performance and large vaults

paperwiki is built to stay responsive with thousands of notes and on slow
storage, including Termux and Android shared storage. Nothing is indexed at
startup, and the tag list is designed to open before its index is complete.

## Where the speed comes from

- **No startup scan.** `setup()` registers commands, highlights, and the `<Tab>`
  mapping; it does not walk the vault.
- **Async tag index.** The tag picker opens immediately and builds its index
  in small time slices while it is visible, so Neovim stays responsive. Rows
  appear when the build finishes.
- **Incremental cache.** Parsed tags are cached per note. An unchanged note is
  not read again; only its stat fingerprint is checked.
- **Async previews.** Tag previews read files with libuv callbacks and are
  bounded by `tags.preview` limits, so a huge note cannot stall the picker.
- **Delegated pickers.** Note selection, full-text search, and previews use
  fzf-lua, which streams through `rg`, `fd`, or `grep` instead of loading the
  whole vault into Lua.

## The tag index

The cache is enabled by default (`tags.cache = true`). For every note it
stores the modification time, change time, size, and parsed tag occurrences.
On each run:

1. Notes are enumerated with `rg` or `fd`, so additions and deletions are
   always detected.
2. Notes whose stat fingerprint did not change are skipped.
3. Only changed notes are read and parsed.

The first build on an existing vault reads every note once. After that, opening
the tag picker over an unchanged large vault costs a directory listing and stat
calls, not a full read of the vault.

The cache lives under `stdpath("cache")` by default and is scoped to the wiki
root, so different vaults never share an index. Deleting the cache only forces
the next build to re-read notes; it does not affect tag usage history.

## Tuning

| Setting | Default | Notes |
| --- | --- | --- |
| `tags.cache` | `true` | Leave enabled. Disabling it re-reads every note on every tag picker open. |
| `tags.cache_path` | `stdpath("cache")/paperwiki/tags-<root hash>.json` | Keep it on fast local storage rather than a slow shared volume. |
| `tags.preview.max_files` | `25` | Lower it if tag previews feel expensive. |
| `tags.preview.max_matches` | `40` | Total matches shown in one preview. |
| `tags.preview.max_per_file` | `5` | Matches shown per note. |
| `tags.preview.max_bytes` | `2 MiB` | Larger notes are not previewed. |
| `tags.preview.max_line` | `400` | Long lines are clipped around the match. |

See [Configuration](./configuration.md) for all options.

## Termux and slow devices

- Install ripgrep and fzf for the best experience. `fd` is supported as a
  fallback for tag indexing, and `grep` is a fallback for fzf-lua's search:
  `pkg install neovim ripgrep fd fzf`.
- `rg` is preferred for indexing because it overlaps directory reads, which
  matters on FUSE-backed shared storage.
- Keep Neovim's cache and state on internal storage; the default
  `stdpath("cache")` and `stdpath("state")` locations already do this.
- The first tag-index build is the expensive part. Later runs reuse unchanged
  notes, so the cost does not grow with how often you open the picker.
- Full-text search and the note picker still scan the vault on each use. They
  are only as fast as `rg` and the storage; the tag index is the part that is
  cached.

For an Obsidian vault, see [Obsidian compatibility](./obsidian.md).

## Benchmarking

Contributors can run the synthetic benchmark with `just bench`. It reports
cold and warm tag-index builds, parsing a large note with fences/comments, a
100-jump link-navigation pass, and a large list-toggle range.
