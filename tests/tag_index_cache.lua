-- Run: nvim --headless -u NONE -l tests/tag_index_cache.lua
vim.opt.rtp:prepend(vim.fn.getcwd())

assert(vim.fn.executable("rg") == 1 or vim.fn.executable("fd") == 1, "tags tests require rg or fd")

local root = vim.fn.tempname() .. "-wiki"
local cache_path = vim.fn.tempname() .. "-index.json"
vim.fn.mkdir(root, "p")
require("paperwiki").setup({ wiki_root = root, tags = { cache_path = cache_path } })
local index = require("paperwiki.tags.index")

local function write(rel, lines)
	local path = root .. "/" .. rel
	vim.fn.mkdir(vim.fs.dirname(path), "p")
	vim.fn.writefile(lines, path)
	return path
end

local function remove(rel)
	vim.fn.delete(root .. "/" .. rel, "rf")
end

local function tag_names(built)
	local names = {}
	for tag in pairs(built) do
		names[#names + 1] = tag
	end
	table.sort(names)
	return table.concat(names, ",")
end

local function check(expected, label)
	local got = tag_names(index.build_index(root))
	assert(got == expected, ("%s: expected [%s], got [%s]"):format(label, expected, got))
end

write("a.md", { "#alpha in a", "body #alpha" })
write("b.md", { "#beta in b" })
write("nested/c.md", { "#gamma in c" })
check("alpha,beta,gamma", "initial build")
check("alpha,beta,gamma", "warm rebuild")

-- Changed contents are picked up without a directory change.
write("a.md", { "no tags here at all" })
check("beta,gamma", "content replaced")
write("a.md", { "#delta in a" })
check("beta,delta,gamma", "tag changed")

-- Added and removed notes.
write("d.md", { "#epsilon in d" })
check("beta,delta,epsilon,gamma", "note added")
remove("b.md")
check("delta,epsilon,gamma", "note removed")

-- Nested directory edits and removals.
write("nested/c.md", { "#zeta in c" })
check("delta,epsilon,zeta", "nested content changed")
remove("nested")
check("delta,epsilon", "nested directory removed")

-- Renamed directory keeps its notes, under the new path.
write("moved/renamed.md", { "#eta in moved" })
check("delta,epsilon,eta", "nested note added")
vim.uv.fs_rename(root .. "/moved", root .. "/moved2")
check("delta,epsilon,eta", "directory renamed")

-- Cached refs keep enough data for the references picker.
local built = index.build_index(root)
local eta = built.eta and built.eta.refs[1]
assert(eta, "eta ref missing")
assert(eta.text == "#eta in moved", "cached text mismatch: " .. tostring(eta.text))
assert(eta.lnum == 1 and eta.start == 1 and eta.stop == 4, "cached positions mismatch")
assert(eta.source == "inline", "cached source mismatch")
assert(built.eta.files[root .. "/moved2/renamed.md"], "cached file path mismatch")

-- A same-size edit is detected through mtime/ctime, not just size.
write("same.md", { "#alpha1" })
check("alpha1,delta,epsilon,eta", "same-size note added")
write("same.md", { "#beta22" })
local shifted = os.time() + 5
vim.uv.fs_utime(root .. "/same.md", shifted, shifted)
check("beta22,delta,epsilon,eta", "same-size content changed")

-- A corrupt cache must not break indexing.
vim.fn.writefile({ "{not json" }, cache_path)
check("beta22,delta,epsilon,eta", "corrupt cache")
local decoded = vim.json.decode(table.concat(vim.fn.readfile(cache_path), "\n"))
assert(type(decoded.version) == "number", "cache was not rewritten")

vim.fn.delete(root, "rf")
vim.fn.delete(cache_path)
print("tag index cache tests passed")
