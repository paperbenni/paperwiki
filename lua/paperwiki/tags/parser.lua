local M = {}

local function has_letter(tag)
	for i = 1, #tag do
		local b = tag:byte(i)
		if b >= 128 or (b >= 65 and b <= 90) or (b >= 97 and b <= 122) then
			return true
		end
	end
	return false
end

local function is_hex_color(tag)
	return tag:match("^%x%x%x$")
		or tag:match("^%x%x%x%x$")
		or tag:match("^%x%x%x%x%x%x$")
		or tag:match("^%x%x%x%x%x%x%x%x$")
end

local function is_tag_char(c)
	if c == "" then
		return false
	end
	return c:byte() >= 128 or c:match("[%w_/%-]") ~= nil
end

local function valid_tag(tag)
	return tag ~= ""
		and has_letter(tag)
		and not is_hex_color(tag)
		and tag:sub(1, 1) ~= "/"
		and tag:sub(-1) ~= "/"
		and not tag:find("//", 1, true)
end

---Find inline tags in a line. Tags must be at the start of the line or
---preceded by whitespace, which also rules out URLs and link anchors.
local function inline_tags(line)
	local tags = {}
	local init = 1
	while true do
		local i = line:find("#", init, true)
		if not i then
			break
		end
		local prev = i > 1 and line:sub(i - 1, i - 1) or ""
		if (i == 1 or prev:match("%s")) and is_tag_char(line:sub(i + 1, i + 1)) then
			local j = i + 1
			while j <= #line and is_tag_char(line:sub(j, j)) do
				j = j + 1
			end
			local tag = line:sub(i + 1, j - 1)
			if valid_tag(tag) then
				tags[#tags + 1] = { tag = tag:lower(), start = i, stop = j - 1 }
			end
			init = j
		else
			init = i + 1
		end
	end
	return tags
end

---Replace inline code spans with NUL bytes so their contents are not
---mistaken for tags. The length is preserved for column positions.
local function blank_inline_code(line)
	local out = {}
	local i, n = 1, #line
	while i <= n do
		if line:sub(i, i) == "`" then
			local j = i
			while j <= n and line:sub(j, j) == "`" do
				j = j + 1
			end
			local close_start, close_end = line:find(string.rep("`", j - i), j, true)
			if close_start then
				out[#out + 1] = string.rep("\0", close_end - i + 1)
				i = close_end + 1
			else
				out[#out + 1] = line:sub(i)
				break
			end
		else
			out[#out + 1] = line:sub(i, i)
			i = i + 1
		end
	end
	return table.concat(out)
end

local function is_fence(line)
	return line:match("^%s*```") ~= nil or line:match("^%s*~~~") ~= nil
end

local function frontmatter_end(lines)
	if not lines[1] or not lines[1]:match("^%-%-%-%s*$") then
		return 0
	end
	for i = 2, #lines do
		if lines[i]:match("^%-%-%-%s*$") or lines[i]:match("^%.%.%.%s*$") then
			return i
		end
	end
	return 0
end

local function trim_span(line, start_col, end_col)
	local s = line:sub(start_col, end_col)
	local leading = #(s:match("^%s*") or "")
	local trailing = #(s:match("%s*$") or "")
	local text = s:sub(leading + 1, #s - trailing)
	return text, start_col + leading, start_col + leading + #text - 1
end

---Parse one scalar YAML tag value, stripping quotes and a leading `#`.
local function clean_scalar(line, start_col, end_col)
	local text, s, e = trim_span(line, start_col, end_col)
	if text == "" then
		return nil
	end
	local quote = text:sub(1, 1)
	if (quote == '"' or quote == "'") and text:sub(-1) == quote then
		text = text:sub(2, -2)
		s = s + 1
		e = e - 1
	end
	if text:sub(1, 1) == "#" then
		text = text:sub(2)
	end
	if text == "" or text:find("%s") or not valid_tag(text) then
		return nil
	end
	for i = 1, #text do
		if not is_tag_char(text:sub(i, i)) then
			return nil
		end
	end
	return text:lower(), s, e
end

---Extract tags from YAML frontmatter (`tags: [a, b]` or a `tags:` list).
local function frontmatter_tags(lines, last_line)
	local out = {}
	local in_tags = false
	for i = 2, last_line - 1 do
		local line = lines[i]
		local indent, key = line:match("^(%s*)([%w_-]+)%s*:")
		if key then
			key = key:lower()
			if key == "tags" or key == "tag" then
				in_tags = true
				local colon = line:find(":", #indent + 1, true)
				local open = line:find("[", colon + 1, true)
				local close = open and line:find("]", open + 1, true)
				if open and close then
					local pos = open + 1
					while pos < close do
						local comma = line:find(",", pos, true)
						local stop = (comma and comma <= close) and (comma - 1) or (close - 1)
						local tag, s, e = clean_scalar(line, pos, stop)
						if tag then
							out[#out + 1] = { tag = tag, lnum = i, start = s, stop = e, source = "frontmatter" }
						end
						if not comma or comma > close then
							break
						end
						pos = comma + 1
					end
				else
					local tag, s, e = clean_scalar(line, colon + 1, #line)
					if tag then
						out[#out + 1] = { tag = tag, lnum = i, start = s, stop = e, source = "frontmatter" }
					end
				end
			else
				in_tags = false
			end
		elseif in_tags then
			local _, _, item_start, item = line:find("^%s*%-%s+()(.+)$")
			if item then
				local tag, s, e = clean_scalar(line, item_start, #line)
				if tag then
					out[#out + 1] = { tag = tag, lnum = i, start = s, stop = e, source = "frontmatter" }
				end
			end
		end
	end
	return out
end

---Extract all tag occurrences from a markdown buffer/file.
local function lines_tags(lines, file)
	local out = {}
	local fm_end = frontmatter_end(lines)

	for _, tag in ipairs(frontmatter_tags(lines, fm_end)) do
		tag.file = file
		tag.text = lines[tag.lnum]
		out[#out + 1] = tag
	end

	local in_fence = false
	for i = fm_end + 1, #lines do
		local line = lines[i]
		if is_fence(line) then
			in_fence = not in_fence
		elseif not in_fence then
			for _, tag in ipairs(inline_tags(blank_inline_code(line))) do
				tag.lnum = i
				tag.file = file
				tag.source = "inline"
				tag.text = line
				out[#out + 1] = tag
			end
		end
	end
	return out
end

local function add_file(index, file, prefix)
	local rel = file:sub(#prefix + 1)
	if rel:match("^%.[^/]+/") or rel:match("/%.[^/]+/") then
		return
	end
	local ok, lines = pcall(vim.fn.readfile, file)
	if not ok then
		return
	end
	local mtime = vim.fn.getftime(file)
	for _, tag in ipairs(lines_tags(lines, file)) do
		local entry = index[tag.tag]
		if not entry then
			entry = { tag = tag.tag, refs = {}, files = {} }
			index[tag.tag] = entry
		end
		entry.refs[#entry.refs + 1] = tag
		entry.files[file] = mtime
	end
end

---Build the tag index for a wiki root.
---@param root string
---@return table<string, { tag: string, refs: table[], files: table<string, number> }>
function M.build_index(root)
	local index = {}
	local prefix = root .. "/"
	for _, file in ipairs(vim.fn.globpath(root, "**/*.md", false, true)) do
		add_file(index, file, prefix)
	end
	return index
end

---Build the tag index in small slices so the picker can stay responsive.
---@param root string
---@param cb fun(index: table)
---@param cancelled? fun(): boolean
function M.build_index_async(root, cb, cancelled)
	local index = {}
	local prefix = root .. "/"
	local files = vim.fn.globpath(root, "**/*.md", false, true)
	local i = 1
	local function step()
		if cancelled and cancelled() then
			return
		end
		local deadline = vim.uv.hrtime() + 8 * 1000000
		while i <= #files and vim.uv.hrtime() < deadline do
			add_file(index, files[i], prefix)
			i = i + 1
		end
		if i <= #files then
			vim.schedule(step)
		else
			cb(index)
		end
	end
	vim.schedule(step)
end

---Return the tag name under the cursor, if any.
function M.tag_at_cursor()
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	col = col + 1
	local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
	local fm_end = frontmatter_end(lines)

	if row <= fm_end then
		for _, tag in ipairs(frontmatter_tags(lines, fm_end)) do
			if tag.lnum == row and col >= tag.start and col <= tag.stop then
				return tag.tag
			end
		end
		return
	end

	-- Only the current line is parsed; find whether it is inside a fence
	-- without running the full tag extraction over the whole buffer.
	local in_fence = false
	for i = fm_end + 1, row - 1 do
		if is_fence(lines[i]) then
			in_fence = not in_fence
		end
	end
	if in_fence or is_fence(lines[row]) then
		return
	end

	for _, tag in ipairs(inline_tags(blank_inline_code(lines[row]))) do
		if col >= tag.start and col <= tag.stop then
			return tag.tag
		end
	end
end

return M
