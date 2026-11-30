# Vim help

The plugin ships its manual as Vim help, so it is available without the docs
site:

```vim
:help paperwiki
```

The same content is split into these help tags:

| Tag | Section |
| --- | --- |
| `:help paperwiki` | Main manual |
| `:help paperwiki-setup` | Setup and configuration |
| `:help paperwiki-keymaps` | Keymaps and commands |
| `:help paperwiki-commands` | The `:PaperWiki` subcommands |
| `:help paperwiki-tags` | Tags and frecency |
| `:help paperwiki-references` | Tag references picker |
| `:help paperwiki-daily` | Daily notes |
| `:help paperwiki-calendar` | Calendar |
| `:help paperwiki-links` | Link handling |
| `:help paperwiki-link-navigation` | Tab link navigation |
| `:help paperwiki-lists` | Markdown lists |
| `:help paperwiki-api` | API reference |
| `:help paperwiki-events` | Events and autocmds |

If the tags are missing after a manual installation, generate them with:

```vim
:helptags ~/.local/share/nvim/site/pack/*/start/paperwiki/doc
```

Plugin managers such as lazy.nvim generate help tags automatically.
