-- Run: nvim --headless -u NONE -l tests/markdown_edge_cases.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local api = vim.api
local root = vim.fn.tempname() .. "-wiki"
vim.fn.mkdir(root, "p")
local wiki = require("paperwiki")
wiki.setup({ wiki_root = root, tags = { usage_path = vim.fn.tempname() .. "-tags.json" } })
local parser = require("paperwiki.tags.parser")

local counter = 0
local function write(lines)
	counter = counter + 1
	local path = ("%s/edge-%03d.md"):format(root, counter)
	vim.fn.writefile(lines, path)
	return path
end

local function refs_label(file)
	local refs = parser.file_tags(file)
	assert(refs, "could not parse " .. file)
	local out = {}
	for _, ref in ipairs(refs) do
		out[#out + 1] = ref.tag .. "@" .. ref.lnum
	end
	return table.concat(out, ",")
end

local function check(label, lines, expected)
	local got = refs_label(write(lines))
	assert(got == expected, ("%s: expected [%s], got [%s]"):format(label, expected, got))
end

print("== fenced code ==")
check("longer fence with inner triple", {
	"````",
	"#inside",
	"```",
	"#stillinside",
	"````",
	"#outside",
}, "outside@6")
check("longer closing fence", { "```", "#inside", "````", "#outside" }, "outside@4")
check("tilde fence containing backticks", {
	"~~~",
	"#inside",
	"```",
	"#stillinside",
	"~~~",
	"#outside",
}, "outside@6")
check("five backticks containing four and three", {
	"`````",
	"````",
	"#inside",
	"```",
	"#stillinside",
	"`````",
	"#outside",
}, "outside@7")
check("shorter fence does not close", {
	"````",
	"#inside",
	"```",
	"#stillinside",
	"````",
}, "")
check("backtick info string with backtick is not a fence", { "```foo``` #outside" }, "outside@1")
check("tilde info string may contain backticks", {
	"~~~ info ` here",
	"#inside",
	"~~~",
	"#outside",
}, "outside@4")

print("== indented code and nested lists ==")
check("indented and tabbed code ignored", {
	"    #include <stdio.h>",
	"\t#tabbed",
	"    - #nested-list",
	"#top",
}, "nested-list@3,top@4")

print("== html comments ==")
check("inline comment", { "#visible <!-- #hidden --> #also" }, "visible@1,also@1")
check("multiline comment", {
	"#visible",
	"<!--",
	"#hidden",
	"-->",
	"#after",
}, "visible@1,after@5")
check("comment containing a fence", {
	"<!--",
	"```",
	"#hidden",
	"-->",
	"#outside",
}, "outside@5")
check("code span containing a comment opener", { "`<!--` #tag", "#next" }, "tag@1,next@2")

print("== frontmatter ==")
check("frontmatter block list and body", {
	"---",
	"tags:",
	"  - alpha",
	'  - "beta"',
	"---",
	"#body",
}, "alpha@3,beta@4,body@6")
check("frontmatter hash comment is not a tag", {
	"---",
	"tags: #not-a-tag",
	"title: x",
	"---",
	"#body",
}, "body@5")
check("quoted frontmatter hash is a tag", {
	"---",
	'tags: ["#quoted"]',
	"---",
}, "quoted@2")
check("leading rule is not swallowed as frontmatter", { "---", "#body", "---" }, "body@2")
check("frontmatter with a key parses the body after it", { "---", "title: x", "---", "#body" }, "body@4")

print("== unicode and boundaries ==")
check("unicode letters, emoji rejected", { "#café #日本語 #🎉 #Über" }, "café@1,日本語@1,über@1")
check("tag case", { "#Tag #tag" }, "tag@1,tag@1")
check("escaped hash", { [[ \#escaped #real]] }, "real@1")
check("multi-backtick code spans", { "`` #notag `` #yes", "` #also-not ` #also" }, "yes@1,also@2")
check("hex colors are not tags", { "#fff #deadbeef #abc #tag" }, "tag@1")

print("== tag_at_cursor ==")
local function new_buffer(lines)
	vim.cmd("enew!")
	local buf = api.nvim_get_current_buf()
	counter = counter + 1
	api.nvim_buf_set_name(buf, ("%s/cursor-%03d.md"):format(root, counter))
	vim.bo[buf].filetype = "markdown"
	api.nvim_buf_set_lines(buf, 0, -1, false, lines)
	return buf
end

local function tag_at(lines, row, col, expected, label)
	new_buffer(lines)
	api.nvim_win_set_cursor(0, { row, col })
	local got = wiki.tag_at_cursor()
	assert(got == expected, ("%s: expected %s, got %s"):format(label, vim.inspect(expected), vim.inspect(got)))
end

tag_at({ "text #project here" }, 1, 5, "project", "tag under cursor")
tag_at({ "text #project here" }, 1, 12, "project", "last tag character")
tag_at({ "text #project here" }, 1, 13, nil, "after tag")
tag_at({ "---", "tags: [alpha]", "---", "#body" }, 2, 8, "alpha", "frontmatter tag")
tag_at({ "```", "#hidden", "```", "#shown" }, 2, 0, nil, "tag in fence")
tag_at({ "```", "#hidden", "```", "#shown" }, 4, 0, "shown", "tag after fence")
tag_at({ "    #hidden" }, 1, 4, nil, "tag in indented code")
tag_at({ "<!-- #hidden -->" }, 1, 6, nil, "tag in comment")
tag_at({ [[ \#hidden #shown]] }, 1, 2, nil, "escaped tag")

vim.fn.delete(root, "rf")
print("Markdown edge tests passed")
vim.cmd("qa!")
