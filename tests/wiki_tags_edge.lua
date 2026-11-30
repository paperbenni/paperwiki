-- Run: nvim --headless -u NONE -l tests/wiki_tags_edge.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local fzf_dir = os.getenv("FZF_LUA_DIR") or (vim.fn.stdpath("data") .. "/lazy/fzf-lua")
if vim.fn.isdirectory(fzf_dir) == 1 then
	vim.opt.rtp:prepend(fzf_dir)
end

local root = vim.fn.tempname() .. "-wiki"
vim.fn.mkdir(root, "p")
require("paperwiki").setup({ wiki_root = root, tags = { usage_path = vim.fn.tempname() .. "-tags.json" } })

local function write(rel, lines, flags)
	local path = root .. "/" .. rel
	vim.fn.writefile(lines, path, flags or "")
	return path
end

write("front.md", { "---", "tags: [front, other]", "---", "", "body #front" })
write("long.md", { string.rep("x", 1000) .. " #long " .. string.rep("y", 500) })
write("utf8.md", { "héllo wörld #utf8" })
write("crlf.md", { "#crlf\r", "body #crlf\r", "" }, "b")

local fzf = require("fzf-lua")
local captured
local function capture(entries, opts)
	if type(entries) == "function" then
		local list, done = {}, false
		entries(function(line)
			if line == nil then
				done = true
			else
				list[#list + 1] = line
			end
		end)
		assert(
			vim.wait(5000, function()
				return done
			end),
			"tag indexing timed out"
		)
		entries = list
	end
	captured = { entries = entries, opts = opts }
end
fzf.fzf_exec = capture

local wiki = require("paperwiki")
wiki.tags()
assert(captured, "fzf_exec was not called")

local function all_text(entry)
	local text, hls = {}, {}
	for _, line in ipairs(entry.content) do
		if type(line) == "string" then
			text[#text + 1] = line
		else
			local parts = {}
			for _, part in ipairs(line) do
				parts[#parts + 1] = type(part) == "string" and part or part[1]
				if type(part) == "table" and part[2] then
					hls[part[2]] = true
				end
			end
			text[#text + 1] = table.concat(parts)
		end
	end
	return table.concat(text, "\n"), hls
end

local function preview_for(tag)
	local entry_str
	for _, entry in ipairs(captured.entries) do
		if entry:match("\t" .. tag .. "$") then
			entry_str = entry
		end
	end
	assert(entry_str, "missing picker entry for " .. tag)
	local previewer = require("fzf-lua.previewer").new(captured.opts.previewer, captured.opts)
	local result
	previewer:parse_entry(entry_str, function(entry)
		result = entry
	end)
	assert(
		vim.wait(3000, function()
			return result ~= nil
		end),
		"preview timed out for " .. tag
	)
	return all_text(result)
end

local front, front_hls = preview_for("front")
assert(front:find("tags: [front, other]", 1, true), "frontmatter line missing\n" .. front)
assert(front:find("body #front", 1, true), "inline occurrence missing\n" .. front)
assert(front_hls.Special, "frontmatter/inline tag not highlighted")

local long, long_hls = preview_for("long")
assert(long:find("#long", 1, true), "long line should be clipped around the tag\n" .. long)
assert(long_hls.Special, "long-line tag not highlighted")

local utf8 = preview_for("utf8")
assert(utf8:find("héllo wörld #utf8", 1, true), "utf8 line broken\n" .. utf8)

local crlf = preview_for("crlf")
assert(crlf:find("#crlf", 1, true), "crlf tag missing\n" .. crlf)
assert(not crlf:find("\r", 1, true), "crlf not stripped\n" .. crlf)

print("wiki tag edge tests passed")
