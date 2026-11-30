-- Run: nvim --headless -u NONE -l tests/list.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local api = vim.api
local wiki = require("paperwiki")

local function set_lines(lines)
	api.nvim_buf_set_lines(0, 0, -1, false, lines)
end

local function get_lines()
	return api.nvim_buf_get_lines(0, 0, -1, false)
end

local function expect(lines, expected)
	set_lines(lines)
	wiki.toggle_list_item(1, #lines)
	assert(
		vim.deep_equal(get_lines(), expected),
		"expected " .. vim.inspect(expected) .. ", got " .. vim.inspect(get_lines())
	)
end

-- Plain items get an unchecked box.
expect({ "- one", "* two", "+ three", "1. four", "1) five" }, {
	"- [ ] one",
	"* [ ] two",
	"+ [ ] three",
	"1. [ ] four",
	"1) [ ] five",
})

-- Checkbox cycles.
expect({ "- [ ] todo" }, { "- [X] todo" })
expect({ "- [x] done" }, { "- [ ] done" })
expect({ "- [X] done" }, { "- [ ] done" })
expect({ "- [-] wip" }, { "- [X] wip" })

-- Indentation, tabs, and spacing are preserved.
expect({ "\t  - [ ] nested  " }, { "\t  - [X] nested  " })
expect({ "  2. [x] numbered" }, { "  2. [ ] numbered" })

-- Non-list lines are left alone and report no change.
set_lines({ "plain text", "-not a list", "---" })
assert(wiki.toggle_list_item(1, 3) == false)
assert(vim.deep_equal(get_lines(), { "plain text", "-not a list", "---" }))

-- A range only toggles list lines.
set_lines({ "- [ ] one", "not a list", "- [x] two" })
assert(wiki.toggle_list_item(1, 3) == true)
assert(vim.deep_equal(get_lines(), { "- [X] one", "not a list", "- [ ] two" }), vim.inspect(get_lines()))

-- Default range is the cursor line.
set_lines({ "- [ ] one", "- [ ] two" })
api.nvim_win_set_cursor(0, { 2, 0 })
assert(wiki.toggle_list_item() == true)
assert(vim.deep_equal(get_lines(), { "- [ ] one", "- [X] two" }), vim.inspect(get_lines()))

print("List tests passed")
vim.cmd("qa!")
