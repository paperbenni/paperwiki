-- Run: nvim --headless -u NONE -l tests/daily.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local api = vim.api
local root = vim.fn.tempname() .. "-wiki"
vim.fn.mkdir(root, "p")
local wiki = require("paperwiki")
wiki.setup({ wiki_root = root })
local daily = require("paperwiki.daily")

assert(daily.parse_date("2024-02-29") ~= nil, "leap day should parse")
assert(daily.parse_date("2023-02-29") == nil, "invalid leap day should fail")
assert(daily.parse_date("2024-02-30") == nil, "impossible day should fail")
assert(daily.parse_date("nope") == nil)
assert(daily.valid_date("2024-02-29"))
assert(not daily.valid_date("2024-02-30"))

assert(daily.date_from_filename("2024-02-29.md") == "2024-02-29")
assert(daily.date_from_filename("2024-02-30.md") == nil)
assert(daily.date_from_filename("note.md") == nil)

local invalid = daily.daily_path("2024-02-30")
assert(daily.open_daily("2024-02-30") == false, "invalid date should be rejected")
assert(api.nvim_buf_get_name(0) ~= invalid, "invalid date must not open a buffer")
assert(vim.fn.filereadable(invalid) == 0, "invalid date must not create a file")

assert(daily.open_daily("2024-02-29") == true)
assert(api.nvim_buf_get_name(0) == daily.daily_path("2024-02-29"), api.nvim_buf_get_name(0))

vim.fn.writefile({ "note" }, root .. "/diary/2024-02-29.md")
vim.fn.writefile({ "bad" }, root .. "/diary/2024-02-30.md")
assert(vim.deep_equal(daily.daily_dates(), { "2024-02-29" }), vim.inspect(daily.daily_dates()))

vim.fn.delete(root, "rf")
print("Daily tests passed")
vim.cmd("qa!")
