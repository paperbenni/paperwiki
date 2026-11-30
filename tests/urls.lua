-- Run: nvim --headless -u NONE -l tests/urls.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.o.hidden = true
local api = vim.api
local root = vim.fn.tempname() .. "-wiki"
vim.fn.mkdir(root, "p")
local wiki = require("paperwiki")
wiki.setup({ wiki_root = root })
local links = require("paperwiki.links")

local counter = 0
local function new_buffer(lines)
	vim.cmd("enew!")
	local buf = api.nvim_get_current_buf()
	counter = counter + 1
	api.nvim_buf_set_name(buf, ("%s/url-%03d.md"):format(root, counter))
	vim.bo[buf].filetype = "markdown"
	api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	return buf
end

local function start_treesitter(buf)
	local ok = pcall(vim.treesitter.start, buf, "markdown")
	if not ok then
		return false
	end
	local parser = vim.treesitter.get_parser(buf, "markdown", { error = false })
	if parser then
		parser:parse(true)
	end
	return true
end

local function url_at(lines, row, col, label, ts)
	local buf = new_buffer(lines)
	if ts then
		start_treesitter(buf)
	end
	api.nvim_win_set_cursor(0, { row, col })
	local url = links.url_at_cursor()
	return url, label
end

local function expect_url(lines, row, col, expected, label, ts)
	local got = url_at(lines, row, col, label, ts)
	assert(got == expected, ("%s: expected %s, got %s"):format(label, vim.inspect(expected), vim.inspect(got)))
end

local function expect_nil(lines, row, col, label, ts)
	expect_url(lines, row, col, nil, label, ts)
end

local function col_of(line, needle)
	local col = line:find(needle, 1, true)
	assert(col, "test setup: missing " .. needle)
	return col - 1
end

print("== url_at_cursor ==")
local bare = "text https://example.com/path"
expect_url({ bare }, 1, col_of(bare, "https"), "https://example.com/path", "bare URL")
expect_url({ bare }, 1, col_of(bare, "https"), "https://example.com/path", "bare URL (treesitter)", true)
expect_url({ "see https://example.com/path." }, 1, 4, "https://example.com/path", "trailing punctuation")
expect_url({ "file://" .. root .. "/note.md" }, 1, 0, "file://" .. root .. "/note.md", "bare file URL")
expect_nil({ "https\\://escaped.example" }, 1, 0, "escaped URL")

local md = "text [link](https://example.com/path)"
expect_url({ md }, 1, col_of(md, "https"), "https://example.com/path", "markdown destination")
expect_url({ md }, 1, col_of(md, "link"), "https://example.com/path", "markdown link text (treesitter)", true)
expect_url({ "[[Note]]" }, 1, 2, nil, "wiki link text")
expect_url({ "[id]: https://example.com/x" }, 1, 6, nil, "link reference definition")

print("== code, comments, and frontmatter ==")
local code = "`https://code.example` text"
expect_nil({ code }, 1, col_of(code, "https"), "inline code")
expect_nil({ "```", "https://fenced.example", "```" }, 2, 0, "fenced code")
expect_nil({ "````", "```", "https://fenced.example", "````" }, 3, 0, "longer fence")
expect_nil({ "    https://indented.example" }, 1, 4, "indented code")
expect_nil({ "<!-- https://comment.example -->" }, 1, 5, "html comment")
local mixed = "# visible https://outside.example <!-- https://hidden.example -->"
expect_url({ mixed }, 1, col_of(mixed, "https://outside"), "https://outside.example", "url outside comment")
expect_nil({ mixed }, 1, col_of(mixed, "https://hidden"), "url inside comment")
expect_nil({
	"---",
	"source: https://frontmatter.example",
	"---",
	"body",
}, 2, 8, "frontmatter value")
expect_url({
	"---",
	"#body https://outside.example",
	"---",
}, 2, col_of("#body https://outside.example", "https"), "https://outside.example", "leading rule body")

print("== open_url_at_cursor ==")
local function open_at(lines, row, col)
	local buf = new_buffer(lines)
	api.nvim_win_set_cursor(0, { row, col })
	return links.open_url_at_cursor(), buf
end

local target = root .. "/target with space.md"
vim.fn.writefile({ "one", "two", "three" }, target)
local encoded = (target:gsub("([^%w/._-])", function(char)
	return ("%%%02X"):format(char:byte())
end))
local file_url = "file://" .. encoded .. "#L2"
local opened, before = open_at({ "open " .. file_url }, 1, 5)
assert(opened == true, "file URL was not handled")
assert(
	vim.fn.fnamemodify(api.nvim_buf_get_name(0), ":p") == vim.fn.fnamemodify(target, ":p"),
	"wrong buffer opened: " .. api.nvim_buf_get_name(0)
)
assert(api.nvim_win_get_cursor(0)[1] == 2, "line anchor not applied")
assert(before ~= api.nvim_get_current_buf(), "expected a different buffer")

local http_url = "https://example.com/open"
local ui_open = vim.ui.open
local opened_url
vim.ui.open = function(url)
	opened_url = url
end
local handled = open_at({ "open " .. http_url }, 1, 5)
vim.ui.open = ui_open
assert(handled == true, "http URL was not handled")
assert(opened_url == http_url, "vim.ui.open got " .. vim.inspect(opened_url))

local handled_none, current = open_at({ "plain text" }, 1, 0)
assert(handled_none == false and current == api.nvim_get_current_buf(), "plain line should not be handled")

print("== open_file_url ==")
local function open_file(url)
	vim.cmd("enew!")
	return links.open_file_url(url)
end

open_file("file://" .. encoded .. "#L2")
assert(api.nvim_win_get_cursor(0)[1] == 2, "percent-encoded path or #L2 failed")

open_file("file://localhost" .. encoded .. "#L99")
assert(api.nvim_win_get_cursor(0)[1] == 3, "line anchor should clamp to the buffer")

open_file("file://" .. encoded .. "#line=3")
assert(api.nvim_win_get_cursor(0)[1] == 3, "#line= anchor failed")

local messages = {}
local original_notify = vim.notify
vim.notify = function(message)
	messages[#messages + 1] = message
end
open_file("file://" .. encoded .. "/missing.md")
assert(#messages == 1 and messages[1]:find("not found", 1, true), "missing file should notify")
messages = {}
open_file("file://" .. root)
assert(#messages == 1 and messages[1]:find("not a file", 1, true), "directory should notify")
messages = {}
open_file("file://remotehost/share/note.md")
assert(#messages == 1 and messages[1]:find("remote", 1, true), "remote file URL should notify")
vim.notify = original_notify

vim.fn.delete(root, "rf")
print("URL tests passed")
vim.cmd("qa!")
