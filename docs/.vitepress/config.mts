import { defineConfig } from 'vitepress'

export default defineConfig({
  title: 'paperwiki',
  description: 'A fast plain-folder markdown wiki for Neovim, compatible with Obsidian vaults and built on fzf-lua.',
  base: '/paperwiki/',
  lastUpdated: true,
  srcExclude: ['public/**'],
  sitemap: { hostname: 'https://paperbenni.xyz/paperwiki/' },
  themeConfig: {
    nav: [
      { text: 'Guide', link: '/guide/getting-started' },
      { text: 'Reference', link: '/reference/api' },
      { text: 'GitHub', link: 'https://github.com/paperbenni/paperwiki' }
    ],
    sidebar: [
      {
        text: 'Start here',
        items: [
          { text: 'Getting started', link: '/guide/getting-started' },
          { text: 'Obsidian compatibility', link: '/guide/obsidian' },
          { text: 'Performance and large vaults', link: '/guide/performance' },
          { text: 'Configuration', link: '/guide/configuration' }
        ]
      },
      {
        text: 'Using paperwiki',
        items: [
          { text: 'Notes and search', link: '/guide/notes' },
          { text: 'Tags', link: '/guide/tags' },
          { text: 'Daily notes', link: '/guide/daily-notes' },
          { text: 'Calendar', link: '/guide/calendar' },
          { text: 'Links and navigation', link: '/guide/links' },
          { text: 'Markdown lists', link: '/guide/markdown-lists' },
          { text: 'mkdnflow integration', link: '/guide/mkdnflow' }
        ]
      },
      {
        text: 'Reference',
        items: [
          { text: 'API', link: '/reference/api' },
          { text: 'Keymaps and commands', link: '/reference/keymaps' },
          { text: 'Vim help', link: '/reference/help' }
        ]
      }
    ],
    search: { provider: 'local' },
    outline: { level: [2, 3] },
    socialLinks: [{ icon: 'github', link: 'https://github.com/paperbenni/paperwiki' }],
    footer: {
      message: 'Released under the MIT License.',
      copyright: 'Copyright © 2026 paperbenni'
    }
  }
})
