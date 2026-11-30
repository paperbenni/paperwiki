-- Synthetic benchmark for paperwiki's hot paths.
-- Run with: just bench
-- Optional: PAPERWIKI_BENCH_NOTES and PAPERWIKI_BENCH_LINES override sizes.
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.o.hidden = true
local api = vim.api
local uv = vim.uv

local function now_ms()
	return uv.hrtime() / 1e6
end

local notes = tonumber(os.getenv("PAPERWIKI_BENCH_NOTES") or "") or 750
local lines_per_note = tonumber(os.getenv("PAPERWIKI_BENCH_LINES") or "") or 80
local root = vim.fn.tempname() .. "-bench-wiki"
vim.fn.mkdir(root, "p")
local cache_path = vim.fn.tempname() .. "-bench-cache.json"
require("paperwiki").setup({ wiki_root = root, tags = { cache_path = cache_path } })

for i = 1, notes do
	local lines = {}
	for j = 1, lines_per_note do
		if j % 13 == 0 then
			lines[j] = ("- [ ] item %d with a [link](https://example.com/%d) and #tag%d"):format(j, j, j % 12)
		elseif j % 29 == 0 then
			lines[j] = "```"
		elseif j % 31 == 0 then
			lines[j] = "    #not-a-tag in indented code https://code.example"
		else
			lines[j] = ("body line %d with plain text and #tag%d"):format(j, i % 12)
		end
	end
	local dir = ("%s/folder-%02d"):format(root, i % 25)
	vim.fn.mkdir(dir, "p")
	vim.fn.writefile(lines, ("%s/note-%04d.md"):format(dir, i))
end

local index = require("paperwiki.tags.index")
local t0 = now_ms()
local built = index.build_index(root)
local cold = now_ms() - t0
local tag_count = vim.tbl_count(built)

t0 = now_ms()
built = index.build_index(root)
local warm = now_ms() - t0

local parser = require("paperwiki.tags.parser")
local big = {}
for i = 1, 5000 do
	if i % 17 == 0 then
		big[i] = "    #include <stdio.h>"
	elseif i % 23 == 0 then
		big[i] = "<!-- #commented --> https://hidden.example"
	elseif i % 37 == 0 then
		big[i] = "````"
		big[i + 1] = "#inside"
		big[i + 2] = "```"
		big[i + 3] = "#still-inside"
		big[i + 4] = "````"
	else
		big[i] = ("line %d text #tag%d https://example.com/%d"):format(i, i % 30, i)
	end
end
local big_path = root .. "/big.md"
vim.fn.writefile(big, big_path)
t0 = now_ms()
local refs = parser.file_tags(big_path)
local parse_ms = now_ms() - t0

-- Link navigation over a large buffer.
vim.cmd("enew")
local buf = api.nvim_get_current_buf()
api.nvim_buf_set_name(buf, root .. "/nav.md")
vim.bo[buf].filetype = "markdown"
local nav_lines = {}
for i = 1, 10000 do
	if i % 5 == 0 then
		nav_lines[i] = ("text [link](https://example.com/%d) and #tag%d"):format(i, i % 20)
	else
		nav_lines[i] = ("plain line %d"):format(i)
	end
end
api.nvim_buf_set_lines(buf, 0, -1, false, nav_lines)
vim.cmd("normal! gg")
local links = require("paperwiki.links")
t0 = now_ms()
for _ = 1, 100 do
	links.next_link()
end
local nav_ms = now_ms() - t0

-- List toggle over a large range.
vim.cmd("enew")
buf = api.nvim_get_current_buf()
api.nvim_buf_set_name(buf, root .. "/list.md")
local list_lines = {}
for i = 1, 10000 do
	list_lines[i] = (i % 3 == 0) and ("- [ ] item " .. i) or ("plain " .. i)
end
api.nvim_buf_set_lines(buf, 0, -1, false, list_lines)
local list = require("paperwiki.list")
t0 = now_ms()
list.toggle_list_item(1, #list_lines)
local list_ms = now_ms() - t0

t0 = now_ms()
list.toggle_list_item(1, 1)
local list_first_ms = now_ms() - t0

t0 = now_ms()
list.toggle_list_item(#list_lines, #list_lines)
local list_last_ms = now_ms() - t0

print(("notes=%d lines/note=%d tags=%d"):format(notes, lines_per_note, tag_count))
print(("tag index cold: %.1f ms"):format(cold))
print(("tag index warm: %.1f ms"):format(warm))
print(("parse 5000-line tricky note: %.1f ms (%d refs)"):format(parse_ms, #(refs or {})))
print(("100 next_link jumps in 10k-line buffer: %.1f ms"):format(nav_ms))
print(("toggle 10k-line range: %.1f ms"):format(list_ms))
print(("toggle first/last line of 10k-line buffer: %.1f / %.1f ms"):format(list_first_ms, list_last_ms))

vim.fn.delete(root, "rf")
vim.fn.delete(cache_path)
vim.cmd("qa!")
