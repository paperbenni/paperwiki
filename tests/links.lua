-- Run: nvim --headless -u NONE -l tests/links.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local api = vim.api
local root = vim.fn.tempname() .. "-wiki"
vim.fn.mkdir(root, "p")
local wiki = require("paperwiki")
wiki.setup({ wiki_root = root })

local function new_markdown(name, lines)
	vim.cmd("enew")
	local buf = api.nvim_get_current_buf()
	api.nvim_buf_set_name(buf, name)
	vim.bo[buf].filetype = "markdown"
	api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	api.nvim_win_set_cursor(0, { 1, 0 })
	return buf
end

local buf = new_markdown(root .. "/note.md", {
	"intro [md](https://example.com) and [[Wiki Note]]",
	"`[code](https://code.example) #notatag` and text",
	"<https://auto.example>",
	"[ref][id]",
	"```",
	"[fenced](https://fenced.example)",
	"```",
	"![image](https://img.example)",
	"- https://bare.example/path?q=1",
	"- file:///tmp/example.md",
	"text #project here",
	"#fff is not a tag",
	"# heading",
})

-- The buffer-local Tab mapping is installed inside the wiki root.
local tab = vim.fn.maparg("<Tab>", "n", false, true)
assert(tab.buffer == 1, "Tab mapping missing in wiki markdown buffer")
assert(type(tab.callback) == "function", "Tab mapping has no callback")
local shift_tab = vim.fn.maparg("<S-Tab>", "n", false, true)
assert(shift_tab.buffer == 1, "Shift-Tab mapping missing in wiki markdown buffer")
assert(type(shift_tab.callback) == "function", "Shift-Tab mapping has no callback")

local function cursor()
	return api.nvim_win_get_cursor(0)
end

local function expect_cursor(row, col, label)
	local c = cursor()
	assert(c[1] == row and c[2] == col, ("%s: expected %d:%d, got %d:%d"):format(label, row, col, c[1], c[2]))
end

local line1 = api.nvim_buf_get_lines(buf, 0, 1, false)[1]
local md_col = line1:find("[md]", 1, true) - 1
local wiki_col = line1:find("[[", 1, true) - 1
local line8 = api.nvim_buf_get_lines(buf, 7, 8, false)[1]
assert(line8:find("![image]", 1, true) == 1, "test setup")
local line11 = api.nvim_buf_get_lines(buf, 10, 11, false)[1]
local tag_col = line11:find("#project", 1, true) - 1

-- Forward order: line 1 inline, wiki link, autolink, reference link, image.
api.nvim_win_set_cursor(0, { 1, 0 })
assert(wiki.next_link())
expect_cursor(1, md_col, "first link")
assert(wiki.next_link())
expect_cursor(1, wiki_col, "wiki link")
assert(wiki.next_link())
expect_cursor(3, 0, "autolink")
assert(wiki.next_link())
expect_cursor(4, 0, "reference link")
assert(wiki.next_link())
expect_cursor(8, 0, "image link")
assert(wiki.next_link())
expect_cursor(9, 2, "bare URL")
assert(wiki.next_link())
expect_cursor(10, 2, "bare file URL")
assert(wiki.next_link())
expect_cursor(11, tag_col, "tag")
assert(wiki.tag_at_cursor() == "project", "tag under cursor should be project")
assert(wiki.next_link())
expect_cursor(1, md_col, "wrap forward")

-- Backward order wraps too.
assert(wiki.prev_link())
expect_cursor(11, tag_col, "wrap backward to tag")
assert(wiki.prev_link())
expect_cursor(10, 2, "previous bare file URL")
assert(wiki.prev_link())
expect_cursor(9, 2, "previous bare URL")
assert(wiki.prev_link())
expect_cursor(8, 0, "previous image")
assert(wiki.prev_link())
expect_cursor(4, 0, "previous reference link")

-- The mappings do the same as next_link()/prev_link().
api.nvim_win_set_cursor(0, { 1, 0 })
tab.callback()
expect_cursor(1, md_col, "Tab mapping")
api.nvim_win_set_cursor(0, { 1, 0 })
shift_tab.callback()
expect_cursor(11, tag_col, "Shift-Tab mapping")

-- Markdown outside the wiki root does not get the mapping.
local outside = api.nvim_create_buf(false, true)
api.nvim_set_current_buf(outside)
api.nvim_buf_set_name(outside, vim.fn.tempname() .. "-outside.md")
vim.bo[outside].filetype = "markdown"
local outside_tab = vim.fn.maparg("<Tab>", "n", false, true)
assert(next(outside_tab) == nil, "Tab mapping leaked outside the wiki")
local outside_shift_tab = vim.fn.maparg("<S-Tab>", "n", false, true)
assert(next(outside_shift_tab) == nil, "Shift-Tab mapping leaked outside the wiki")
assert(wiki.next_link() == false, "no links should return false")

vim.fn.delete(root, "rf")
print("Link tests passed")
vim.cmd("qa!")
