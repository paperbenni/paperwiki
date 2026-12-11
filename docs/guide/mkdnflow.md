# mkdnflow integration

paperwiki does not depend on
[mkdnflow.nvim](https://github.com/jakewvincent/mkdnflow.nvim), but the two
work well together. mkdnflow follows wiki-note links, while paperwiki handles
URLs and tags. This is also the usual way to follow `[[wiki links]]` in an
Obsidian vault from Neovim.

A typical `on_attach` for markdown buffers:

```lua
on_attach = function(bufnr)
  local links = require("mkdnflow").links
  local wiki = require("paperwiki")

  vim.keymap.set("n", "<CR>", function()
    if wiki.open_url_at_cursor() then
      return
    end

    local tag = wiki.tag_at_cursor()
    if tag then
      wiki.tag_references(tag)
    elseif links.getLinkUnderCursor() then
      vim.cmd("MkdnFollowLink")
    else
      vim.api.nvim_feedkeys(
        vim.api.nvim_replace_termcodes("<CR>", true, false, true),
        "n",
        false
      )
    end
  end, { buffer = bufnr, desc = "Follow URL/tag/link or default <CR>" })
end
```

Order matters:

1. URL links are handled by paperwiki.
2. Tags open the tag references picker.
3. Wiki-note links are left to mkdnflow.
4. Everything else gets normal `<CR>` behavior.

mkdnflow can also provide path resolution and link concealment; paperwiki only
needs the wiki root for its own pickers.

## Disable mkdnflow's `<Tab>` mappings

mkdnflow maps normal-mode `<Tab>`/`<S-Tab>` to its own next/previous-link jump
by default (`MkdnNextLink`/`MkdnPrevLink`), and it attaches them on `FileType`
after paperwiki's buffer-local mappings — so they silently replace paperwiki's
Tab navigation. mkdnflow's search does not recognize bare URLs or `#tags`, so
on a note containing only those, `<Tab>` appears to do nothing. Disable
mkdnflow's mappings in its `setup()` so paperwiki is the single owner of
`<Tab>`:

```lua
mappings = {
  MkdnNextLink = false,
  MkdnPrevLink = false,
}
```
