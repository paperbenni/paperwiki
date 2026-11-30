-- Run: nvim --headless -u NONE -l tests/links_edge_cases.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local api = vim.api
local root = vim.fn.tempname() .. "-wiki"
vim.fn.mkdir(root, "p")
local wiki = require("paperwiki")
wiki.setup({ wiki_root = root })

local counter = 0
local function new_buffer(lines)
	vim.cmd("enew!")
	local buf = api.nvim_get_current_buf()
	counter = counter + 1
	api.nvim_buf_set_name(buf, ("%s/links-%03d.md"):format(root, counter))
	vim.bo[buf].filetype = "markdown"
	api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	api.nvim_win_set_cursor(0, { 1, 0 })
	return buf
end

local function first_link(lines)
	new_buffer(lines)
	if not wiki.next_link() then
		return nil
	end
	local cursor = api.nvim_win_get_cursor(0)
	return { cursor[1], cursor[2] + 1 }
end

local function expect_link(label, lines, row, col)
	local got = first_link(lines)
	assert(
		got and got[1] == row and got[2] == col,
		("%s: expected %d:%d, got %s"):format(label, row, col, vim.inspect(got))
	)
end

local function link_positions(lines)
	new_buffer(lines)
	local positions, seen = {}, {}
	for _ = 1, 20 do
		if not wiki.next_link() then
			break
		end
		local cursor = api.nvim_win_get_cursor(0)
		local key = cursor[1] .. ":" .. (cursor[2] + 1)
		if seen[key] then
			break
		end
		seen[key] = true
		positions[#positions + 1] = key
	end
	return positions
end

local function expect_no_link(label, lines)
	local got = first_link(lines)
	assert(got == nil, ("%s: expected no link, got %s"):format(label, vim.inspect(got)))
end

print("== false positives ==")
expect_no_link("escaped brackets", { [[\[not a link\] text]] })
expect_no_link("escaped destination", { [[\[not a link\](destination)]] })
expect_no_link("link reference definition", { "[id]: https://example.com/x" })
expect_no_link("code span", { "`https://code.example`" })

print("== code and comments ==")
expect_link("longer fence", {
	"````",
	"https://fenced.example",
	"```",
	"https://still-fenced.example",
	"````",
	"https://outside.example",
}, 6, 1)
expect_link("indented code", { "    https://code.example", "https://outside.example" }, 2, 1)
expect_link("html comment", { "<!-- https://hidden.example -->", "https://outside.example" }, 2, 1)
expect_link("frontmatter", { "---", "source: https://hidden.example", "---", "https://outside.example" }, 4, 1)
expect_link("reference definition then link", {
	"[id]: https://hidden.example",
	"[[visible]]",
}, 2, 1)

print("== link forms ==")
expect_link("nested brackets", { "[outer [inner] text](https://example.com)" }, 1, 1)
local badge_positions = link_positions({ "[badge ![alt](img.png)](https://example.com)" })
assert(vim.tbl_contains(badge_positions, "1:1"), "badge image link missing: " .. vim.inspect(badge_positions))
expect_link("wiki link", { "[[Note#Heading|alias]]" }, 1, 1)
expect_link("obsidian embed", { "![[embedded note]]" }, 1, 2)
expect_link("angle destination", { "[x](<https://example.com/a b>)" }, 1, 1)
expect_link("balanced url parentheses", { "[x](https://example.com/a_(b))" }, 1, 1)

print("== cache invalidation ==")
local buf = new_buffer({ "plain text" })
assert(wiki.next_link() == false, "buffer without links should have no links")
api.nvim_buf_set_lines(buf, 0, -1, false, { "plain text", "[[new link]]" })
assert(wiki.next_link(), "new link was not picked up after editing")
local cursor = api.nvim_win_get_cursor(0)
assert(cursor[1] == 2 and cursor[2] == 0, "wrong cursor after cache invalidation: " .. vim.inspect(cursor))

vim.fn.delete(root, "rf")
print("Link edge tests passed")
vim.cmd("qa!")
