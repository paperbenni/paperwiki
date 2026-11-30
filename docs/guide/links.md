# Links and navigation

paperwiki provides link helpers for your own `<CR>` mapping and a built-in
`<Tab>` mapping for moving between links in a note.

## Following links

```lua
local wiki = require("paperwiki")

wiki.open_url_at_cursor() -- true when a link was handled
wiki.url_at_cursor()      -- URL under the cursor, or nil
wiki.open_url(url)
wiki.open_file_url(url)
```

`open_url_at_cursor()` recognizes:

- `http://` and `https://` URLs
- `file://` URLs, including `#L42` line anchors
- markdown links and wiki links through treesitter
- bare URLs

Links inside code spans/blocks, HTML comments, and YAML frontmatter are
ignored.

A typical `<CR>` mapping:

```lua
vim.keymap.set("n", "<CR>", function()
  if require("paperwiki").open_url_at_cursor() then
    return
  end
  vim.api.nvim_feedkeys(
    vim.api.nvim_replace_termcodes("<CR>", true, false, true),
    "n",
    false
  )
end, { desc = "Follow URL or default <CR>" })
```

To also follow wiki notes with mkdnflow, see
[mkdnflow integration](./mkdnflow.md).

## Link navigation with Tab

In a markdown buffer inside `wiki_root`, normal-mode `<Tab>` and `<S-Tab>`
move to the next or previous link/tag and wrap at the ends of the buffer.
Press `<CR>` on a tag to open the tag references picker.

Recognized link forms:

- `[text](destination)`
- `[[wiki link]]`
- `[text][reference]`
- `<https://autolink>`
- bare `https://` and `file://` URLs
- `#tag`
- `![alt](image)`

Obsidian-style wiki links such as `[[note|alias]]` are recognized for
navigation. To follow them, use [mkdnflow](./mkdnflow.md) or a custom mapping;
paperwiki only resolves `http(s)://` and `file://` links itself. See
[Obsidian compatibility](./obsidian.md).

Frontmatter, inline code, fenced and indented code blocks, HTML comments, and
link reference definitions are skipped.

The API also exposes backward navigation:

```lua
require("paperwiki").next_link()
require("paperwiki").prev_link()
```

Both mappings are buffer-local and only installed for markdown buffers
under `wiki_root`. It is set up by `paperwiki.setup()`.
