-- Run: nvim --headless -u NONE -l tests/tag_refs_frecency.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
local fzf_dir = os.getenv("FZF_LUA_DIR") or (vim.fn.stdpath("data") .. "/lazy/fzf-lua")
if vim.fn.isdirectory(fzf_dir) == 1 then
	vim.opt.rtp:prepend(fzf_dir)
end

assert(vim.fn.executable("rg") == 1 or vim.fn.executable("fd") == 1, "tests require rg or fd")

local root = vim.fn.tempname() .. "-wiki"
local usage_path = vim.fn.tempname() .. "-tags.json"
vim.fn.mkdir(root, "p")
require("paperwiki").setup({ wiki_root = root, tags = { usage_path = usage_path, cache = false } })
local canon_root = require("paperwiki.config").root()

local function write(rel, lines)
	local path = root .. "/" .. rel
	vim.fn.writefile(lines, path)
	return path
end

write("aaa.md", { "#mytag in aaa one", "second #mytag in aaa" })
write("bbb.md", { "#mytag in bbb" })
write("ccc.md", { "#mytag in ccc" })

-- aaa is the oldest but seeded as the hot note for this tag; ccc is newest.
local stamp = 1700000000
vim.uv.fs_utime(root .. "/aaa.md", stamp, stamp)
vim.uv.fs_utime(root .. "/bbb.md", stamp + 100, stamp + 100)
vim.uv.fs_utime(root .. "/ccc.md", stamp + 200, stamp + 200)

local now = os.time()
vim.fn.writefile({
	vim.json.encode({
		version = 1,
		tags = {},
		tag_files = {
			mytag = {
				[canon_root .. "/aaa.md"] = { score = 2, uses = 2, last = now },
			},
		},
	}),
}, usage_path)

local fzf = require("fzf-lua")
local captured
fzf.fzf_exec = function(entries, opts)
	captured = { entries = entries, opts = opts }
end
local opened
fzf.actions.file_edit_or_qf = function(selected)
	opened = selected
end

require("paperwiki").tag_references("mytag")
assert(captured, "fzf_exec was not called")

local function files_of(entries)
	local files = {}
	for _, entry in ipairs(entries) do
		files[#files + 1] = entry:match("^([^\t]+)"):match("^([^\t:]+):")
	end
	return files
end

-- Frecency first (aaa, grouped), then mtime (ccc before bbb before ... aaa's
-- newer-but-unscored peers), not plain path order.
local files = files_of(captured.entries)
assert(
	table.concat(files, ",") == "aaa.md,aaa.md,ccc.md,bbb.md",
	"unexpected first order: " .. table.concat(files, ",")
)

-- Opening both aaa mentions records aaa once for this tag.
captured.opts.actions.enter({ captured.entries[1], captured.entries[2] }, {})
assert(opened and #opened == 2, "action should receive both selected entries")
local usage = vim.json.decode(table.concat(vim.fn.readfile(usage_path), "\n"))
local aaa = usage.tag_files and usage.tag_files.mytag and usage.tag_files.mytag[canon_root .. "/aaa.md"]
assert(aaa, "tag_files entry for aaa missing")
assert(aaa.uses == 3, "aaa should be recorded once per open, got uses=" .. tostring(aaa.uses))

-- A selection as fzf returns it (ANSI stripped) still records the right note.
local stripped_ccc = captured.entries[3]:gsub("\27%[[%d;]*m", "")
captured.opts.actions.enter({ stripped_ccc }, {})
usage = vim.json.decode(table.concat(vim.fn.readfile(usage_path), "\n"))
local ccc = usage.tag_files and usage.tag_files.mytag and usage.tag_files.mytag[canon_root .. "/ccc.md"]
assert(ccc and ccc.uses == 1, "ccc should be recorded from an ANSI-stripped selection")

-- Opening bbb repeatedly makes it outrank aaa on the next listing.
local bbb_entry = captured.entries[4]
for _ = 1, 4 do
	captured.opts.actions.enter({ bbb_entry }, {})
end
require("paperwiki").tag_references("mytag")
files = files_of(captured.entries)
assert(files[1] == "bbb.md", "bbb should rank first after repeated opens, got: " .. table.concat(files, ","))

print("tag references frecency tests passed")
