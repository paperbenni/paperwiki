vim.opt.rtp:prepend(vim.fn.getcwd())
local fzf_dir = os.getenv("FZF_LUA_DIR") or (vim.fn.stdpath("data") .. "/lazy/fzf-lua")
if vim.fn.isdirectory(fzf_dir) == 1 then
	vim.opt.rtp:prepend(fzf_dir)
end
local root = vim.fn.tempname() .. "-wiki"
vim.fn.mkdir(root .. "/diary", "p")
require("paperwiki").setup({ wiki_root = root, tags = { usage_path = vim.fn.tempname() .. "-tags.json" } })
local lines = {}
for i = 1, 29 do
	lines[i] = "line " .. i
end
lines[30] = "#prompt do the thing"
local note = root .. "/diary/2026-07-25.md"
vim.fn.writefile(lines, note)

local captured
require("fzf-lua").fzf_exec = function(entries, opts)
	captured = { entries = entries, opts = opts }
end
require("paperwiki").tag_references("prompt")
assert(captured, "missing capture")
captured.opts.actions.enter({ captured.entries[1] }, captured.opts)
assert(
	vim.fn.fnamemodify(vim.api.nvim_buf_get_name(0), ":p") == vim.fn.fnamemodify(note, ":p"),
	"wrong buffer: " .. vim.api.nvim_buf_get_name(0)
)
local cursor = vim.api.nvim_win_get_cursor(0)
assert(cursor[1] == 30, "wrong cursor line: " .. cursor[1])
assert(cursor[2] == 0, "wrong cursor column: " .. cursor[2])
print("reference open test passed")
