-- Async preview of tag matches, rendered inside fzf-lua.

local config = require("paperwiki.config")
local usage = require("paperwiki.tags.usage")

local uv = vim.uv or vim.loop
local M = {}

local function recent_file_first(a, b)
	if a.mtime and b.mtime and a.mtime ~= b.mtime then
		return a.mtime > b.mtime
	end
	if a.mtime ~= b.mtime then
		return a.mtime ~= nil
	end
	return a.path < b.path
end

---Read one file without blocking the UI. Stats and contents are read with
---libuv callbacks; the final callback always runs in the main loop.
local function read_file_async(path, max_bytes, cb)
	local function fail()
		vim.schedule(function()
			cb(nil)
		end)
	end
	uv.fs_open(path, "r", 420, function(open_err, fd)
		if open_err or not fd then
			return fail()
		end
		uv.fs_fstat(fd, function(stat_err, stat)
			if stat_err or not stat or not stat.size or stat.size <= 0 or stat.size > max_bytes then
				uv.fs_close(fd)
				return fail()
			end
			local chunks, offset = {}, 0
			local function read_more()
				uv.fs_read(fd, stat.size - offset, offset, function(read_err, data)
					if read_err or not data or #data == 0 then
						uv.fs_close(fd)
						return fail()
					end
					chunks[#chunks + 1] = data
					offset = offset + #data
					if offset < stat.size then
						return read_more()
					end
					uv.fs_close(fd)
					vim.schedule(function()
						local lines = vim.split(table.concat(chunks), "\n", { plain = true })
						if lines[#lines] == "" then
							lines[#lines] = nil
						end
						for i = 1, #lines do
							lines[i] = lines[i]:gsub("\r$", "")
						end
						cb({ lines = lines, mtime = stat.mtime and stat.mtime.sec or nil })
					end)
				end)
			end
			read_more()
		end)
	end)
end

local function read_files_async(paths, max_bytes, cb)
	local results = {}
	if #paths == 0 then
		return cb(results)
	end
	local pending = #paths
	for _, path in ipairs(paths) do
		read_file_async(path, max_bytes, function(result)
			results[path] = result or false
			pending = pending - 1
			if pending == 0 then
				cb(results)
			end
		end)
	end
end

local function utf8_floor(s, pos)
	pos = math.max(1, math.min(pos, #s))
	while pos > 1 and s:byte(pos) >= 0x80 and s:byte(pos) < 0xC0 do
		pos = pos - 1
	end
	return pos
end

local function utf8_ceil(s, pos)
	pos = math.max(0, math.min(pos, #s))
	while pos < #s and s:byte(pos + 1) >= 0x80 and s:byte(pos + 1) < 0xC0 do
		pos = pos + 1
	end
	return pos
end

local function truncate_preview_line(line, max_line)
	if #line <= max_line then
		return line
	end
	return line:sub(1, utf8_ceil(line, max_line)) .. "…"
end

---Clip a long match line around the tag so the highlighted occurrence is
---always visible. Returns the display line and the column offset to apply.
local function clip_preview_line(line, anchor, max_line)
	if #line <= max_line then
		return line, 0
	end
	local from = utf8_floor(line, math.max(1, anchor - 80))
	local to = utf8_ceil(line, math.min(#line, from + max_line - 1))
	local prefix = from > 1 and "…" or ""
	local suffix = to < #line and "…" or ""
	return prefix .. line:sub(from, to) .. suffix, #prefix - from + 1
end

---Build rich preview content for one tag. `files` is already sorted by
---recency and limited by the caller so we only read/display a useful slice.
local function build_tag_summary(tag, entry, usage_info, file_data, now, files, opts)
	local content = {}
	local function add(line)
		content[#content + 1] = line
	end

	local notes = vim.tbl_count(entry.files)
	local mentions = #entry.refs
	local stats = ("%d note%s · %d mention%s"):format(
		notes,
		notes == 1 and "" or "s",
		mentions,
		mentions == 1 and "" or "s"
	)
	if usage_info and usage_info.last then
		stats = stats
			.. (" · %d open%s, last used %s"):format(
				usage_info.uses or 0,
				(usage_info.uses or 0) == 1 and "" or "s",
				usage.relative_age(usage_info.last, now)
			)
	end
	add({ { "#" .. tag, "Title" } })
	add({ { stats, "Comment" } })
	add("")

	local wanted = {}
	for _, file in ipairs(files) do
		wanted[file.path] = true
	end
	local by_file = {}
	for _, ref in ipairs(entry.refs) do
		if wanted[ref.file] then
			local list = by_file[ref.file]
			if not list then
				list = {}
				by_file[ref.file] = list
			end
			list[#list + 1] = ref
		end
	end

	local budget = opts.max_matches
	local shown_matches = 0
	for index, file in ipairs(files) do
		if budget <= 0 then
			break
		end
		local refs = by_file[file.path] or {}
		table.sort(refs, function(a, b)
			if a.lnum ~= b.lnum then
				return a.lnum < b.lnum
			end
			return a.start < b.start
		end)
		local data = file_data[file.path]
		local take = data and math.min(#refs, opts.max_per_file, budget) or 0
		if take > 0 then
			budget = budget - take
			shown_matches = shown_matches + take
		end
		local rel = file.rel
		local count = #refs
		local header = { { "▸ ", "Special" }, { rel, "Title" } }
		local meta = ("  ·  %d match%s"):format(count, count == 1 and "" or "es")
		if data and data.mtime then
			meta = meta .. "  ·  " .. os.date("%Y-%m-%d", data.mtime)
		end
		if data and take < count then
			meta = meta .. ("  ·  showing %d"):format(take)
		end
		header[#header + 1] = { meta, "Comment" }
		add(header)
		if not data then
			add({ { "    (unable to read file)", "Comment" } })
		elseif take == 0 then
			add({ { "    (match deleted since the index was built)", "Comment" } })
		else
			local shown = {}
			for j = 1, take do
				shown[j] = refs[j]
			end
			local by_lnum = {}
			for _, ref in ipairs(shown) do
				local list = by_lnum[ref.lnum]
				if not list then
					list = {}
					by_lnum[ref.lnum] = list
				end
				list[#list + 1] = ref
			end
			local lnums = vim.tbl_keys(by_lnum)
			table.sort(lnums)
			local ranges = {}
			for _, lnum in ipairs(lnums) do
				if lnum <= #data.lines then
					local first = math.max(1, lnum - opts.context)
					local last = math.min(#data.lines, lnum + opts.context)
					local range = ranges[#ranges]
					if range and first <= range.last + 1 then
						range.last = math.max(range.last, last)
					else
						ranges[#ranges + 1] = { first = first, last = last }
					end
				end
			end
			for r, range in ipairs(ranges) do
				if r > 1 then
					add({ { "     ⋮", "Comment" } })
				end
				for lnum = range.first, range.last do
					local refs_here = by_lnum[lnum]
					local line = data.lines[lnum] or ""
					local offset = 0
					if refs_here and refs_here[1] then
						line, offset = clip_preview_line(line, refs_here[1].start or 1, opts.max_line)
					else
						line = truncate_preview_line(line, opts.max_line)
					end
					local parts = {}
					if refs_here then
						parts[#parts + 1] = { ("▸%4d │ "):format(lnum), "DiagnosticInfo" }
					else
						parts[#parts + 1] = { (" %4d │ "):format(lnum), "LineNr" }
					end
					local pos = 1
					if refs_here then
						local spans = {}
						for _, ref in ipairs(refs_here) do
							local s = (ref.start or 1) + offset
							local e = (ref.stop or ref.start or 1) + offset
							if e >= 1 and s <= #line then
								spans[#spans + 1] = { math.max(1, s), math.min(e, #line) }
							end
						end
						table.sort(spans, function(a, b)
							return a[1] < b[1]
						end)
						for _, span in ipairs(spans) do
							if span[2] >= pos then
								if span[1] > pos then
									parts[#parts + 1] = { line:sub(pos, span[1] - 1) }
								end
								parts[#parts + 1] = { line:sub(math.max(span[1], pos), span[2]), "Special" }
								pos = span[2] + 1
							end
						end
					end
					if pos <= #line then
						parts[#parts + 1] = { line:sub(pos) }
					end
					add(parts)
				end
			end
		end
		if index < #files then
			add("")
		end
	end
	local skipped = mentions - shown_matches
	if skipped > 0 then
		add("")
		add({
			{
				("… %d more match%s not shown"):format(skipped, skipped == 1 and "" or "es"),
				"Comment",
			},
		})
	end
	return content
end

---Create the fzf-lua previewer class for the tag list.
---@param index table
---@param usage_snapshot table
---@param now integer
---@return table
function M.make_previewer(index, usage_snapshot, now)
	local tags_cfg = config.get().tags
	local preview_cfg = tags_cfg.preview
	local root = config.root()
	local previewer = require("fzf-lua.previewer.builtin").buffer_or_file:extend()
	local cache = {}

	local function make_entry(tag, content)
		return {
			content = content,
			filetype = "text",
			cache_key = "paperwiki-tag:" .. tag,
			title = (" #%s "):format(tag),
		}
	end

	function previewer:parse_entry(entry_str, cb)
		local tag = entry_str:match("\t([^\t\n]+)$")
		if not tag or not index[tag] then
			return make_entry("?", { { { "No tag summary available.", "Comment" } } })
		end
		if cache[tag] then
			return make_entry(tag, cache[tag])
		end
		local files = {}
		for path, mtime in pairs(index[tag].files) do
			files[#files + 1] = {
				path = path,
				rel = config.relative(path, root),
				mtime = type(mtime) == "number" and mtime > 0 and mtime or nil,
			}
		end
		table.sort(files, recent_file_first)
		while #files > preview_cfg.max_files do
			files[#files] = nil
		end
		local paths = {}
		for _, file in ipairs(files) do
			paths[#paths + 1] = file.path
		end
		read_files_async(paths, preview_cfg.max_bytes, function(file_data)
			local content = build_tag_summary(tag, index[tag], usage_snapshot[tag], file_data, now, files, preview_cfg)
			cache[tag] = content
			cb(make_entry(tag, content))
		end)
		return nil
	end

	return previewer
end

return M
