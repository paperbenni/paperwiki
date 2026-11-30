-- Run: nvim --headless -u NONE -l tests/config.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local wiki = require("paperwiki")
local config = require("paperwiki.config")

wiki.setup({ wiki_root = "/tmp/paperwiki-config-one", daily = { range = 5 } })
assert(config.root() == "/tmp/paperwiki-config-one", config.root())
assert(config.get().daily.range == 5)

-- Later partial calls must not reset earlier values.
wiki.setup({ daily = { range = 7 } })
assert(config.root() == "/tmp/paperwiki-config-one", "wiki_root was reset")
assert(config.get().daily.range == 7)

wiki.setup({ wiki_root = "/tmp/paperwiki-config-two" })
assert(config.root() == "/tmp/paperwiki-config-two")
assert(config.get().daily.range == 7, "unrelated options were reset")

print("Config tests passed")
vim.cmd("qa!")
