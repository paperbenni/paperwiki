-- Run: nvim --headless -u NONE -l tests/commands.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.o.hidden = true
local api = vim.api
local root = vim.fn.tempname() .. "-wiki"
local wiki = require("paperwiki")
wiki.setup({ wiki_root = root, daily = { dir = "diary" } })
-- setup() is documented as safe to call more than once.
wiki.setup({ wiki_root = root, daily = { dir = "diary" } })

assert(vim.fn.exists(":PaperWiki") == 2, "missing :PaperWiki")
assert(vim.fn.exists(":PaperWikiNotes") == 0, "separate commands should be gone")

local calendar = require("paperwiki.calendar")
local pickers = require("paperwiki.pickers")
local tags = require("paperwiki.tags")

-- No subcommand defaults to the note picker.
local called
pickers.quick_switch = function()
	called = "notes"
end
vim.cmd("PaperWiki")
assert(called == "notes", "PaperWiki without arguments should open the note picker")

pickers.search = function()
	called = "search"
end
vim.cmd("PaperWiki search")
assert(called == "search")

pickers.dailies = function()
	called = "dailies"
end
vim.cmd("PaperWiki dailies")
assert(called == "dailies")

tags.tags = function()
	called = "tags"
end
vim.cmd("PaperWiki tags")
assert(called == "tags")

-- Tag references accept an argument or fall back to the tag under the cursor.
local seen
tags.tag_references = function(tag)
	seen = tag
end
vim.cmd("enew")
api.nvim_buf_set_lines(0, 0, -1, false, { "text #project here" })
api.nvim_win_set_cursor(0, { 1, 7 })
vim.cmd("PaperWiki tag")
assert(seen == "project", "expected tag under cursor, got " .. vim.inspect(seen))
vim.cmd("PaperWiki tag other")
assert(seen == "other")

-- Calendar passes its optional date through.
local calendar_open = calendar.open
local opened
calendar.open = function(date)
	opened = date
end
vim.cmd("PaperWiki calendar 2026-01-31")
assert(opened == "2026-01-31")
vim.cmd("PaperWiki calendar")
assert(opened == nil)
calendar.open = calendar_open

-- Daily commands open/create notes and reject impossible dates.
vim.cmd("enew")
vim.cmd("PaperWiki daily 2024-02-28")
assert(vim.fn.fnamemodify(api.nvim_buf_get_name(0), ":t") == "2024-02-28.md")

local before = api.nvim_get_current_buf()
local messages = {}
local original_notify = vim.notify
vim.notify = function(message)
	messages[#messages + 1] = message
end
vim.cmd("PaperWiki daily 2024-02-30")
vim.notify = original_notify
assert(api.nvim_get_current_buf() == before, "invalid date must not switch buffers")
assert(#messages == 1 and messages[1]:find("YYYY-MM-DD", 1, true), "expected a date warning")

-- Toggle uses the current line without a range and the selected lines with one.
vim.cmd("enew")
api.nvim_buf_set_lines(0, 0, -1, false, { "- [ ] one", "- [ ] two" })
api.nvim_win_set_cursor(0, { 1, 0 })
vim.cmd("PaperWiki toggle")
local lines = api.nvim_buf_get_lines(0, 0, -1, false)
assert(lines[1] == "- [X] one" and lines[2] == "- [ ] two", vim.inspect(lines))
vim.cmd("1,2PaperWiki toggle")
lines = api.nvim_buf_get_lines(0, 0, -1, false)
assert(lines[1] == "- [ ] one" and lines[2] == "- [X] two", vim.inspect(lines))

-- Unknown subcommands report an error instead of silently doing nothing.
messages = {}
vim.notify = function(message)
	messages[#messages + 1] = message
end
vim.cmd("PaperWiki nonsense")
vim.notify = original_notify
assert(#messages == 1 and messages[1]:find("unknown subcommand", 1, true), vim.inspect(messages))

vim.fn.delete(root, "rf")
print("Command tests passed")
vim.cmd("qa!")
