-- Run: nvim --headless -u NONE -l tests/tag_refs_menu.lua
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
vim.fn.writefile(lines, root .. "/diary/2026-07-25.md")
vim.fn.writefile({ "another #prompt here" }, root .. "/short.md")
-- Same mtime, so the path tie-breaker keeps the historical order assertions.
local stamp = 1700000000
vim.uv.fs_utime(root .. "/diary/2026-07-25.md", stamp, stamp)
vim.uv.fs_utime(root .. "/short.md", stamp, stamp)

local fzf = require("fzf-lua")
local fzf_exec = fzf.fzf_exec
local captured
fzf.fzf_exec = function(entries, opts)
	captured = { entries = entries, opts = opts }
end
local edit_or_qf = fzf.actions.file_edit_or_qf
local action_received
fzf.actions.file_edit_or_qf = function(selected)
	action_received = selected
end

local wiki = require("paperwiki")
wiki.tag_references("prompt")
assert(captured, "fzf_exec was not called")
assert(captured.opts.fzf_opts["--delimiter"] == "\t", "missing delimiter")
assert(captured.opts.fzf_opts["--with-nth"] == "2", "missing with-nth")
assert(captured.opts.previewer == "builtin", "builtin previewer should be kept")

local hidden, visible = captured.entries[1]:match("^([^\t]+)\t(.+)$")
assert(hidden and visible, "entry does not have hidden/visible fields")
assert(hidden:match("^diary/2026%-07%-25%.md:30:1:#prompt do the thing$"), hidden)
assert(visible:find("▸", 1, true), "missing marker")
assert(visible:find("diary/", 1, true) and visible:find("2026-07-25.md", 1, true), "path missing")
assert(visible:find("30:1", 1, true), "line:col missing")
assert(visible:find("#prompt", 1, true), "text missing")
assert(visible:find("\27[1;36m", 1, true), "file name not bold cyan")
assert(visible:find("\27[0;33m", 1, true), "line:col not yellow")
assert(visible:find("\27[0;35m", 1, true), "tag not highlighted")
assert(not visible:find("\t", 1, true), "visible field contains a tab")

-- Both entries should align their line:col column after stripping ANSI.
local function strip_ansi(s)
	return (s:gsub("\27%[[%d;]*m", ""))
end
local plain = strip_ansi(visible)
local marker = plain:find("30:1", 1, true)
local hidden2, visible2 = captured.entries[2]:match("^([^\t]+)\t(.+)$")
assert(hidden2 and visible2, "second entry malformed")
local lnum2, col2 = hidden2:match(":(%d+):(%d+):")
assert(lnum2, "second hidden field malformed: " .. hidden2)
local plain2 = strip_ansi(visible2)
local marker2 = plain2:find(lnum2 .. ":" .. col2, 1, true)
assert(marker and marker2, "line:col column not found\n" .. plain .. "\n" .. plain2)
assert(marker == marker2, ("line:col columns not aligned: %d vs %d\n%s\n%s"):format(marker, marker2, plain, plain2))

-- The hidden field must still drive the file-opening action.
captured.opts.actions.enter({ captured.entries[1] }, {})
assert(action_received and #action_received == 1, "action did not receive one entry")
assert(action_received[1] == hidden, "action received the wrong field: " .. tostring(action_received[1]))
captured.opts.actions.enter({ captured.entries[1], captured.entries[2] }, {})
assert(#action_received == 2, "multi-select action did not receive both entries")
assert(action_received[1] == hidden and action_received[2] == hidden2, "multi-select fields wrong")

-- The builtin previewer must parse the hidden path/line/col from the raw entry.
local previewer = require("fzf-lua.previewer").new(captured.opts.previewer, captured.opts)
assert(previewer, "previewer could not be instantiated")
local preview_entry = previewer:parse_entry(captured.entries[1], function(entry)
	preview_entry = entry
end)
assert(preview_entry, "previewer returned nil")
assert(preview_entry.path, "previewer did not find the file path")
assert(preview_entry.path:match("diary/2026%-07%-25%.md$"), "wrong preview path: " .. tostring(preview_entry.path))
assert(preview_entry.line == 30, "wrong preview line: " .. tostring(preview_entry.line))
assert(preview_entry.col == 1, "wrong preview col: " .. tostring(preview_entry.col))

fzf.fzf_exec = fzf_exec
fzf.actions.file_edit_or_qf = edit_or_qf
print("tag references menu tests passed")
