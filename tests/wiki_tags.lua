-- Run: nvim --headless -u NONE -l tests/wiki_tags.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

assert(vim.fn.executable("rg") == 1 or vim.fn.executable("fd") == 1, "tags tests require rg or fd")
local fzf_dir = os.getenv("FZF_LUA_DIR") or (vim.fn.stdpath("data") .. "/lazy/fzf-lua")
if vim.fn.isdirectory(fzf_dir) == 1 then
	vim.opt.rtp:prepend(fzf_dir)
end

local root = vim.fn.tempname() .. "-wiki"
local usage_path = vim.fn.tempname() .. "-tags.json"
local cache_path = vim.fn.tempname() .. "-index.json"
vim.fn.mkdir(root, "p")
require("paperwiki").setup({
	wiki_root = root,
	tags = { usage_path = usage_path, cache_path = cache_path },
})

local function write(rel, lines)
	local path = root .. "/" .. rel
	vim.fn.mkdir(vim.fs.dirname(path), "p")
	vim.fn.writefile(lines, path)
	return path
end

write("a.md", { "#alpha in a", "body #alpha" })
write("b.md", { "#alpha in b" })
write("c.md", { "#alpha in c" })
write("d.md", { "#beta in d" })
write("e.md", { "#gamma in e" })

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
wiki.tag_references("gamma")
wiki.tag_references("gamma")
wiki.tags()
assert(captured, "fzf_exec was not called")

local order = {}
for _, entry in ipairs(captured.entries) do
	order[#order + 1] = entry:match("\t([^\t]+)$")
end
assert(order[1] == "gamma", "gamma should rank first, got: " .. vim.inspect(order))
assert(order[2] == "alpha", "alpha should rank second, got: " .. vim.inspect(order))

local usage = vim.json.decode(table.concat(vim.fn.readfile(usage_path), "\n"))
assert(usage.tags.gamma, "usage entry missing")
assert(math.abs(usage.tags.gamma.score - 2) < 0.01, "expected gamma score 2, got " .. usage.tags.gamma.score)
assert(usage.tags.gamma.uses == 2, "expected gamma uses 2")

local entry_str
for _, entry in ipairs(captured.entries) do
	if entry:match("\tgamma$") then
		entry_str = entry
	end
end
assert(entry_str, "gamma picker entry missing")

local previewer = require("fzf-lua.previewer").new(captured.opts.previewer, captured.opts)
local result
previewer:parse_entry(entry_str, function(entry)
	result = entry
end)
assert(
	vim.wait(3000, function()
		return result ~= nil
	end),
	"preview timed out"
)

local text, hls = {}, {}
for _, line in ipairs(result.content) do
	if type(line) == "string" then
		text[#text + 1] = line
	else
		local parts = {}
		for _, part in ipairs(line) do
			local value = type(part) == "string" and part or part[1]
			parts[#parts + 1] = value
			if type(part) == "table" and part[2] then
				hls[part[2]] = true
			end
		end
		text[#text + 1] = table.concat(parts)
	end
end
local preview = table.concat(text, "\n")
assert(preview:find("#gamma", 1, true), "preview header missing\n" .. preview)
assert(preview:find("e.md", 1, true), "preview file name missing\n" .. preview)
assert(preview:find("1 mention", 1, true), "preview stats missing\n" .. preview)
assert(preview:find("in e", 1, true), "preview context missing\n" .. preview)
assert(hls.Special, "tag span was not highlighted")

print("wiki tag tests passed")
