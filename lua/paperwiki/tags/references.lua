-- Tag references picker.

local config = require("paperwiki.config")
local index_builder = require("paperwiki.tags.index")
local usage = require("paperwiki.tags.usage")

local M = {}

local REFERENCE_PATH_WIDTH = 64

local function shorten_reference_path(path)
	if vim.fn.strdisplaywidth(path) <= REFERENCE_PATH_WIDTH then
		return path
	end
	local tail = path
	while vim.fn.strdisplaywidth(tail) > REFERENCE_PATH_WIDTH - 1 and #tail > 0 do
		tail = vim.fn.strcharpart(tail, 1)
	end
	return "…" .. tail
end

---Show all occurrences of a tag.
---@param tag string
---@param index? table<string, { tag: string, refs: table[], files: table<string, number> }>
function M.show(tag, index)
	tag = vim.fn.tolower((tag:gsub("^#", "")))
	local root = config.root()
	index = index or index_builder.build_index(root)
	local entry = index[tag]
	if not entry then
		vim.notify("No references to #" .. tag, vim.log.levels.INFO)
		return
	end
	usage.record(tag)

	-- Rank notes under this tag by (tag, note) frecency, then by modification
	-- time, keeping every mention of a note together in document order.
	local file_scores = {}
	for file, used in pairs(usage.snapshot_tag_files(tag, os.time())) do
		file_scores[file] = used.score
	end

	table.sort(entry.refs, function(a, b)
		local a_score = file_scores[a.file] or 0
		local b_score = file_scores[b.file] or 0
		if a_score ~= b_score then
			return a_score > b_score
		end
		local a_mtime = tonumber(entry.files[a.file]) or 0
		local b_mtime = tonumber(entry.files[b.file]) or 0
		if a_mtime ~= b_mtime then
			return a_mtime > b_mtime
		end
		if a.file ~= b.file then
			return a.file < b.file
		end
		if a.lnum ~= b.lnum then
			return a.lnum < b.lnum
		end
		return a.start < b.start
	end)

	local fzf = require("fzf-lua")
	local ansi = fzf.utils.ansi_codes
	local clear = fzf.utils.ansi_escseq.clear
	local bold_cyan = "\27[1;36m"

	local rows = {}
	local path_width, loc_width = 0, 0
	for _, ref in ipairs(entry.refs) do
		local file = config.relative(ref.file, root)
		local text = ref.text:gsub("\t", "  "):gsub("\r", "")
		local display_text = ref.text
		if ref.start and ref.stop then
			local first = math.max(1, math.min(ref.start, #display_text + 1))
			local last = math.max(first - 1, math.min(ref.stop, #display_text))
			if last >= first then
				display_text = display_text:sub(1, first - 1)
					.. ansi.magenta(display_text:sub(first, last))
					.. display_text:sub(last + 1)
			end
		end
		display_text = display_text:gsub("\t", "  "):gsub("\r", "")
		local loc = ("%d:%d"):format(ref.lnum or 1, ref.start or 1)
		local shown = shorten_reference_path(file)
		path_width = math.max(path_width, vim.fn.strdisplaywidth(shown))
		loc_width = math.max(loc_width, #loc)
		rows[#rows + 1] = {
			file = file,
			shown = shown,
			loc = loc,
			text = text,
			display_text = display_text,
			ref = ref,
		}
	end

	local entries = {}
	for _, row in ipairs(rows) do
		local dir, base = row.shown:match("^(.*/)([^/]+)$")
		base = base or row.shown
		local path_cell
		if dir then
			path_cell = ansi.grey(dir) .. bold_cyan .. base .. clear
		else
			path_cell = bold_cyan .. base .. clear
		end
		entries[#entries + 1] = ("%s:%d:%d:%s\t%s %s%s  %s%s  %s"):format(
			row.file,
			row.ref.lnum or 1,
			row.ref.start or 1,
			row.text,
			ansi.grey("▸"),
			path_cell,
			string.rep(" ", path_width - vim.fn.strdisplaywidth(row.shown)),
			ansi.yellow(row.loc),
			string.rep(" ", loc_width - #row.loc),
			row.display_text
		)
	end

	local ref_by_entry = {}
	for i, row in ipairs(rows) do
		ref_by_entry[entries[i]] = row.ref
	end

	local function wrap_action(action)
		return function(selected, opts)
			-- Record each deliberately opened note once for this tag.
			local recorded, files = {}, {}
			for _, item in ipairs(selected or {}) do
				local file
				local ref = ref_by_entry[item]
				if ref then
					file = ref.file
				else
					-- fzf returns lines with ANSI stripped, so the exact entry
					-- may not match; recover the path from the hidden field.
					local rel = (item:match("^([^\t]+)") or item):match("^(.-):%d+:%d+:")
					if rel then
						file = rel:sub(1, 1) == "/" and rel or root .. "/" .. rel
					end
				end
				if file and not recorded[file] then
					recorded[file] = true
					files[#files + 1] = file
				end
			end
			usage.record_files(tag, files)
			local items = {}
			for _, item in ipairs(selected or {}) do
				items[#items + 1] = item:match("^([^\t]+)") or item
			end
			return action(items, opts)
		end
	end

	fzf.fzf_exec(entries, {
		cwd = root,
		prompt = ("#%s> "):format(tag),
		winopts = { title = (" #%s (%d) "):format(tag, #entries) },
		previewer = "builtin",
		fzf_opts = {
			["--delimiter"] = "\t",
			["--with-nth"] = "2",
			["--no-sort"] = true,
		},
		actions = {
			["enter"] = wrap_action(fzf.actions.file_edit_or_qf),
			["ctrl-s"] = wrap_action(fzf.actions.file_split),
			["ctrl-v"] = wrap_action(fzf.actions.file_vsplit),
			["ctrl-t"] = wrap_action(fzf.actions.file_tabedit),
		},
	})
end

return M
