-- Run: nvim --headless -u NONE -l tests/wiki_tags_ranking.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local fzf_dir = os.getenv("FZF_LUA_DIR") or (vim.fn.stdpath("data") .. "/lazy/fzf-lua")
if vim.fn.isdirectory(fzf_dir) == 1 then
	vim.opt.rtp:prepend(fzf_dir)
end
local root = vim.fn.tempname() .. "-wiki"
local usage_path = vim.fn.tempname() .. "-tags.json"
vim.fn.mkdir(root, "p")
require("paperwiki").setup({ wiki_root = root, tags = { usage_path = usage_path, cache = false } })

vim.fn.writefile({ "#used" }, root .. "/used.md")
for i = 1, 5 do
	vim.fn.writefile({ "#common" }, root .. ("/common-%d.md"):format(i))
end
for i = 1, 2 do
	vim.fn.writefile({ "#many" }, root .. ("/many-%d.md"):format(i))
end
vim.fn.writefile({ "#one" }, root .. "/one.md")

local now = os.time()
vim.fn.writefile({
	vim.json.encode({
		version = 1,
		tags = {
			used = { score = 1, uses = 1, last = now },
		},
	}),
}, usage_path)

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
require("fzf-lua").fzf_exec = capture
require("paperwiki").tags()

local order = {}
for _, entry in ipairs(captured.entries) do
	order[#order + 1] = entry:match("\t([^\t]+)$")
end

assert(order[1] == "used", "usage must outrank note count: " .. vim.inspect(order))
assert(order[2] == "common", "note count should break usage ties: " .. vim.inspect(order))
assert(order[3] == "many", "more notes should come first on a tie: " .. vim.inspect(order))
assert(order[4] == "one", "fewer notes should come last on a tie: " .. vim.inspect(order))
print("tag ranking test passed: " .. vim.inspect(order))
vim.cmd("qa!")
