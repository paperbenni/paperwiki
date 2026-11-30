-- Incremental tag index.
--
-- Rebuilding the index by walking the wiki and reading every note is cheap on
-- a local disk, but painful on Android's FUSE-backed shared storage where each
-- open/stat is a round trip. The cache stores, per note, its stat fingerprint
-- and parsed tag occurrences. Notes are still enumerated on every run (with
-- rg/fd) so adds and deletes are always seen, but only notes whose fingerprint
-- changed are read again. An unchanged wiki therefore costs no file reads.

local config = require("paperwiki.config")
local parser = require("paperwiki.tags.parser")

local uv = vim.uv or vim.loop

local M = {}

local CACHE_VERSION = 3
local SLICE_NS = 8 * 1000000

-- Parallel directory walkers, in order of preference. A plain readdir loop
-- serializes every directory round trip, which is slow on FUSE storage; these
-- tools overlap them. One of them is required.
local LISTERS = {
	{ "rg", { "rg", "--no-config", "--files", "-0", "-L", "--no-ignore", "-g", "*.md" } },
	{
		"fd",
		{ "fd", "--color=never", "-0", "--follow", "--no-ignore", "--type", "f", "--extension", "md", "." },
	},
}

local warned = false

local function warn(message)
	if warned then
		return
	end
	warned = true
	vim.notify(message, vim.log.levels.ERROR)
end

local function cache_enabled()
	return config.get().tags.cache ~= false
end

local function cache_path(root)
	local tags = config.get().tags
	if type(tags.cache_path) == "string" and tags.cache_path ~= "" then
		return vim.fn.expand(tags.cache_path)
	end
	-- One cache per root, so different wikis (or a moved root) never clash.
	local hash = vim.fn.sha256(vim.fn.fnamemodify(root, ":p")):sub(1, 16)
	return vim.fn.stdpath("cache") .. "/paperwiki/tags-" .. hash .. ".json"
end

local function stamp(stat)
	if type(stat) ~= "table" or type(stat.mtime) ~= "table" then
		return nil
	end
	return { sec = stat.mtime.sec, nsec = stat.mtime.nsec or 0 }
end

local function ctime(stat)
	if type(stat) ~= "table" or type(stat.ctime) ~= "table" then
		return nil
	end
	return { sec = stat.ctime.sec, nsec = stat.ctime.nsec or 0 }
end

local function same_stamp(a, b)
	return type(a) == "table" and type(b) == "table" and a.sec == b.sec and (a.nsec or 0) == (b.nsec or 0)
end

local function valid_refs(refs)
	if type(refs) ~= "table" then
		return false
	end
	for _, ref in ipairs(refs) do
		if type(ref) ~= "table" or type(ref[1]) ~= "string" then
			return false
		end
	end
	return true
end

local function load_cache(root)
	if not cache_enabled() then
		return nil
	end
	local ok, lines = pcall(vim.fn.readfile, cache_path(root))
	if not ok or type(lines) ~= "table" then
		return nil
	end
	local decoded, data = pcall(vim.json.decode, table.concat(lines, "\n"))
	if not decoded or type(data) ~= "table" or data.version ~= CACHE_VERSION or data.root ~= root then
		return nil
	end
	if type(data.files) ~= "table" then
		return nil
	end

	local files = {}
	for rel, file in pairs(data.files) do
		if
			type(rel) == "string"
			and type(file) == "table"
			and type(file.mtime) == "table"
			and type(file.size) == "number"
			and valid_refs(file.refs)
		then
			files[rel] = {
				stamp = file.mtime,
				ctime = type(file.ctime) == "table" and file.ctime or nil,
				size = file.size,
				refs = file.refs,
			}
		end
	end
	return { files = files }
end

local function save_cache(root, state)
	if not cache_enabled() then
		return
	end
	local files = {}
	for rel, file in pairs(state.files) do
		if file.refs then
			files[rel] = {
				mtime = file.stamp,
				ctime = file.ctime,
				size = file.size,
				refs = file.refs,
			}
		end
	end
	local ok, json = pcall(vim.json.encode, {
		version = CACHE_VERSION,
		root = root,
		files = files,
	})
	if not ok or type(json) ~= "string" then
		return
	end
	local path = cache_path(root)
	pcall(vim.fn.mkdir, vim.fs.dirname(path), "p")
	local tmp = path .. ".tmp." .. tostring(uv.os_getpid())
	if not pcall(vim.fn.writefile, { json }, tmp) then
		return
	end
	if not uv.fs_rename(tmp, path) then
		pcall(vim.fn.delete, tmp)
	end
end

local function mark_dirty(state, rel)
	local rec = state.files[rel]
	if rec and not rec.dirty then
		rec.dirty = true
		state.dirty[#state.dirty + 1] = rel
	end
end

local function parse_list(output)
	local files = {}
	for rel in (output or ""):gmatch("([^%z\r\n]+)") do
		rel = rel:gsub("\\", "/"):gsub("^%./", "")
		local hidden = false
		for part in rel:gmatch("[^/]+") do
			if part:sub(1, 1) == "." then
				hidden = true
				break
			end
		end
		if rel:match("%.md$") and rel:sub(1, 1) ~= "/" and not rel:find("../", 1, true) and not hidden then
			files[#files + 1] = rel
		end
	end
	table.sort(files)
	return files
end

local function candidates()
	local available = {}
	for _, candidate in ipairs(LISTERS) do
		if vim.fn.executable(candidate[1]) == 1 then
			available[#available + 1] = candidate
		end
	end
	return available
end

---List all notes in the wiki without blocking the UI.
local function list_files_async(root, cb, cancelled)
	local available = candidates()
	if #available == 0 then
		warn("paperwiki: tag indexing requires rg or fd")
		cb(nil)
		return
	end

	local problems = {}
	local index = 1
	local function attempt()
		if cancelled and cancelled() then
			return
		end
		local candidate = available[index]
		if not candidate then
			warn("paperwiki: could not list notes: " .. table.concat(problems, ", "))
			cb(nil)
			return
		end
		local ok = pcall(function()
			vim.system(candidate[2], { cwd = root, text = true }, function(obj)
				vim.schedule(function()
					-- rg exits 1 when there are no matches, which is a valid empty wiki.
					if obj.code == 0 or (obj.code == 1 and (obj.stderr or "") == "") then
						cb(parse_list(obj.stdout))
					else
						problems[#problems + 1] = ("%s exited %s"):format(candidate[1], tostring(obj.code))
						index = index + 1
						attempt()
					end
				end)
			end)
		end)
		if not ok then
			problems[#problems + 1] = candidate[1] .. " failed"
			index = index + 1
			attempt()
		end
	end
	attempt()
end

---Blocking variant for callers that need the index immediately.
local function list_files_sync(root)
	local result, done
	list_files_async(root, function(files)
		result = files
		done = true
	end)
	if not vim.wait(15000, function()
		return done
	end, 5) then
		warn("paperwiki: listing notes timed out")
		return nil
	end
	return result
end

local function unchanged(rec, stat)
	return rec.stamp ~= nil
		and same_stamp(rec.stamp, stamp(stat))
		and rec.size == (stat.size or 0)
		and (rec.ctime == nil or same_stamp(rec.ctime, ctime(stat)))
end

local function visit_file(state, rel, abs)
	state.seen[rel] = true
	local rec = state.files[rel]
	local stat = uv.fs_stat(abs)
	if not stat or stat.type ~= "file" then
		if rec then
			state.files[rel] = nil
			state.changed = true
		end
		return
	end
	if rec then
		if not unchanged(rec, stat) then
			rec.stamp = stamp(stat)
			rec.ctime = ctime(stat)
			rec.size = stat.size or 0
			rec.refs = nil
			mark_dirty(state, rel)
			state.changed = true
		elseif rec.refs == nil then
			mark_dirty(state, rel)
		end
	else
		state.files[rel] = {
			stamp = stamp(stat),
			ctime = ctime(stat),
			size = stat.size or 0,
			refs = nil,
		}
		mark_dirty(state, rel)
		state.changed = true
	end
end

local function collect(state)
	local list = state.pending
	while state.pi <= #list do
		local rel = list[state.pi]
		state.pi = state.pi + 1
		visit_file(state, rel, state.root .. "/" .. rel)
		if state.pi % 32 == 0 then
			coroutine.yield()
		end
	end
end

local function drop_missing(state)
	for rel in pairs(state.files) do
		if not state.seen[rel] then
			state.files[rel] = nil
			state.changed = true
		end
	end
end

local function parse_dirty(state)
	for i, rel in ipairs(state.dirty) do
		local rec = state.files[rel]
		if rec then
			local refs = parser.file_tags(state.root .. "/" .. rel)
			if refs then
				local serialized = {}
				for j, ref in ipairs(refs) do
					serialized[j] = { ref.tag, ref.lnum, ref.start, ref.stop, ref.source, ref.text }
				end
				rec.refs = serialized
			else
				-- Unreadable now: drop it so the next run tries again.
				state.files[rel] = nil
				state.changed = true
			end
		end
		if i % 8 == 0 then
			coroutine.yield()
		end
	end
	state.dirty = {}
end

local function assemble(root, state)
	local index, prefix = {}, root .. "/"
	for rel, rec in pairs(state.files) do
		if rec.refs then
			local path = prefix .. rel
			local mtime = rec.stamp and rec.stamp.sec or 0
			for _, ref in ipairs(rec.refs) do
				local tag = ref[1]
				local entry = index[tag]
				if not entry then
					entry = { tag = tag, refs = {}, files = {} }
					index[tag] = entry
				end
				entry.refs[#entry.refs + 1] = {
					tag = tag,
					lnum = ref[2],
					start = ref[3],
					stop = ref[4],
					source = ref[5],
					text = ref[6],
					file = path,
				}
				entry.files[path] = mtime
			end
		end
	end
	return index
end

local function new_state(root, cache, pending)
	return {
		root = root,
		files = cache and cache.files or {},
		pending = pending,
		pi = 1,
		seen = {},
		dirty = {},
		changed = cache == nil,
	}
end

local function worker(state)
	return coroutine.create(function()
		collect(state)
		drop_missing(state)
		parse_dirty(state)
		return assemble(state.root, state)
	end)
end

local function finish(root, state, ok, result)
	if not ok then
		vim.notify("paperwiki: tag index failed: " .. tostring(result), vim.log.levels.ERROR)
		return nil
	end
	if state.changed then
		save_cache(root, state)
	end
	return result
end

---Build the tag index synchronously. Uses the cache when enabled.
---@param root string
---@return table<string, { tag: string, refs: table[], files: table<string, number> }>
function M.build_index(root)
	local pending = list_files_sync(root)
	if not pending then
		return {}
	end
	local state = new_state(root, load_cache(root), pending)
	local co = worker(state)
	while true do
		local ok, result = coroutine.resume(co)
		if not ok then
			finish(root, state, false, result)
			return {}
		end
		if coroutine.status(co) == "dead" then
			return finish(root, state, true, result) or {}
		end
	end
end

---Build the tag index in small slices so the picker can stay responsive.
---@param root string
---@param cb fun(index: table)
---@param cancelled? fun(): boolean
function M.build_index_async(root, cb, cancelled)
	local cache = load_cache(root)
	list_files_async(root, function(pending)
		if cancelled and cancelled() then
			return
		end
		if not pending then
			cb({})
			return
		end
		local state = new_state(root, cache, pending)
		local co = worker(state)

		local function step()
			if cancelled and cancelled() then
				return
			end
			local deadline = uv.hrtime() + SLICE_NS
			while true do
				local ok, result = coroutine.resume(co)
				if not ok then
					finish(root, state, false, result)
					cb({})
					return
				end
				if coroutine.status(co) == "dead" then
					local index = finish(root, state, true, result)
					cb(index or {})
					return
				end
				if uv.hrtime() >= deadline then
					break
				end
			end
			vim.schedule(step)
		end

		vim.schedule(step)
	end, cancelled)
end

return M
