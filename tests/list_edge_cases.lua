-- Run: nvim --headless -u NONE -l tests/list_edge_cases.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local api = vim.api
local list = require("paperwiki.list")

local function set_lines(lines)
	api.nvim_buf_set_lines(0, 0, -1, false, lines)
end

local function get_lines()
	return api.nvim_buf_get_lines(0, 0, -1, false)
end

local function expect(label, lines, expected, line1, line2)
	set_lines(lines)
	local changed = list.toggle_list_item(line1 or 1, line2 or #lines)
	assert(
		vim.deep_equal(get_lines(), expected),
		("%s: expected %s, got %s"):format(label, vim.inspect(expected), vim.inspect(get_lines()))
	)
	return changed
end

print("== thematic breaks ==")
for _, line in ipairs({ "- - -", "* * *", "___", "  - - -", "---" }) do
	local changed = expect("break " .. line, { line }, { line })
	assert(changed == false, "thematic break changed: " .. line)
end

print("== code and comments ==")
expect("fenced code is skipped", {
	"- [ ] outside",
	"```",
	"- [ ] code",
	"```",
	"- [ ] after",
}, {
	"- [X] outside",
	"```",
	"- [ ] code",
	"```",
	"- [X] after",
})
expect("only code line", { "```", "- [ ] code", "```" }, { "```", "- [ ] code", "```" })
expect("frontmatter is skipped", {
	"---",
	"tags:",
	"  - one",
	"---",
	"- [ ] body",
}, {
	"---",
	"tags:",
	"  - one",
	"---",
	"- [X] body",
})
expect("html comments are skipped", {
	"<!--",
	"- [ ] hidden",
	"-->",
	"- [ ] visible",
}, {
	"<!--",
	"- [ ] hidden",
	"-->",
	"- [X] visible",
})
expect("inline comment", { "- [ ] visible <!-- - [ ] hidden -->" }, { "- [X] visible <!-- - [ ] hidden -->" })

print("== lists and task markers ==")
expect("blockquote list", { "> - [ ] quoted" }, { "> - [X] quoted" })
expect("nested blockquote list", { "> > - [ ] deep" }, { "> > - [X] deep" })
expect("unknown task markers left alone", {
	"- [!] important",
	"- [>] deferred",
	"- [] empty",
}, {
	"- [!] important",
	"- [>] deferred",
	"- [] empty",
})
expect("link at list start is plain content", { "- [link](https://example.com)" }, {
	"- [ ] [link](https://example.com)",
})
expect("range with a break", { "- [ ] one", "- - -", "- [ ] two" }, {
	"- [X] one",
	"- - -",
	"- [X] two",
})
expect("reversed range", { "- [ ] one", "- [ ] two" }, { "- [X] one", "- [X] two" }, 2, 1)

print("List edge tests passed")
vim.cmd("qa!")
