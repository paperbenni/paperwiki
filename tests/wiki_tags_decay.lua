vim.opt.rtp:prepend(vim.fn.getcwd())
local fzf_dir = os.getenv("FZF_LUA_DIR") or (vim.fn.stdpath("data") .. "/lazy/fzf-lua")
if vim.fn.isdirectory(fzf_dir) == 1 then
	vim.opt.rtp:prepend(fzf_dir)
end
local root = vim.fn.tempname() .. "-wiki"
local usage_path = vim.fn.tempname() .. "-tags.json"
vim.fn.mkdir(root, "p")
require("paperwiki").setup({ wiki_root = root, tags = { usage_path = usage_path } })
vim.fn.writefile({ "#old" }, root .. "/old.md")
vim.fn.writefile({ "#new" }, root .. "/new.md")
local now = os.time()
vim.fn.writefile({
	vim.json.encode({
		version = 1,
		tags = {
			old = { score = 100, uses = 100, last = now - 180 * 86400 },
			new = { score = 1, uses = 1, last = now },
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
assert(order[1] == "new", "recent usage should outrank stale usage: " .. vim.inspect(order))
assert(
	captured.entries[1]:find("used just now", 1, true) or captured.entries[1]:find("used 0m", 1, true),
	"new tag age missing"
)
print("decay test passed: " .. vim.inspect(order))
