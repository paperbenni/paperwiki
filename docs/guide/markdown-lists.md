# Markdown lists

paperwiki can toggle markdown checkboxes without relying on Vimwiki's
markdown ftplugin.

Use `:PaperWiki toggle` on the current line, or from Visual mode:

```vim
:'<,'>PaperWiki toggle
```

The same action is available as an API call:

```lua
require("paperwiki").toggle_list_item()          -- current line
require("paperwiki").toggle_list_item(line1, line2) -- range
```

## Behavior

| Current line | After toggle |
| --- | --- |
| `- item` | `- [ ] item` |
| `- [ ] item` | `- [X] item` |
| `- [x] item` | `- [ ] item` |
| `- [X] item` | `- [ ] item` |
| `- [-] item` | `- [X] item` |

Indentation, bullets (`-`, `*`, `+`, `1.`, `1)`), blockquote prefixes, and
spacing are preserved. Non-list lines are left alone. Thematic breaks
(`---`, `- - -`, `* * *`), frontmatter, fenced and indented code blocks, and
HTML comments are skipped. Unsupported task markers such as `[!]`, `[>]`, and
`[]` are left untouched rather than producing a second checkbox.

## Example mapping

Bind `<C-Space>` in markdown buffers. The mapping below works on the current
line in normal mode and on the selection in visual mode:

```lua
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "markdown", "vimwiki" },
  callback = function(args)
    vim.keymap.set({ "n", "v" }, "<C-Space>", function()
      local visual = vim.fn.mode():find("^[vV\22]") ~= nil
      require("paperwiki").toggle_list_item(
        visual and vim.fn.line("v") or nil,
        visual and vim.fn.line(".") or nil
      )
    end, { buffer = args.buf, desc = "Toggle list item" })
  end,
})
```
