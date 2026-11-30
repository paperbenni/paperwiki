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

-- Relative roots are resolved once, so buffer paths and path containment work.
local cwd = vim.fn.getcwd()
local relative_root = vim.fn.tempname() .. "-relative"
vim.fn.mkdir(relative_root .. "/wiki", "p")
vim.fn.chdir(relative_root)
wiki.setup({ wiki_root = "wiki" })
assert(config.root() == vim.fs.normalize(relative_root .. "/wiki"), config.root())
assert(config.contains(relative_root .. "/wiki/note.md"), "relative root did not contain absolute note")
assert(not config.contains(relative_root .. "/wiki2/note.md"), "sibling prefix leaked into root")
vim.fn.chdir(cwd)
vim.fn.delete(relative_root, "rf")

print("Config tests passed")
vim.cmd("qa!")
