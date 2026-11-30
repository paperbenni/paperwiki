local markdown = require("paperwiki.markdown")

local M = {}

local function utf8_char_len(byte)
	if not byte then
		return 0
	elseif byte >= 0xF0 then
		return 4
	elseif byte >= 0xE0 then
		return 3
	elseif byte >= 0xC0 then
		return 2
	end
	return 1
end

---Accept Unicode letters and numbers, but not punctuation, spaces, or emoji.
---`charclass` returns 2 for ASCII/word characters, 1 for punctuation, 3 for
---emoji, and the codepoint for scripts such as CJK.
local function is_unicode_word_char(char)
	local class = vim.fn.charclass(char)
	return class ~= 0 and class ~= 1 and class ~= 3
end

local function tag_char_len(line, i)
	local byte = line:byte(i)
	if not byte then
		return 0
	end
	if byte < 128 then
		return line:sub(i, i):match("[%w_/%-]") and 1 or 0
	end
	local len = utf8_char_len(byte)
	local char = line:sub(i, i + len - 1)
	return is_unicode_word_char(char) and len or 0
end

local function has_letter(tag)
	local i = 1
	while i <= #tag do
		local b = tag:byte(i)
		if b < 128 then
			if (b >= 65 and b <= 90) or (b >= 97 and b <= 122) then
				return true
			end
			i = i + 1
		else
			local len = utf8_char_len(b)
			if is_unicode_word_char(tag:sub(i, i + len - 1)) then
				return true
			end
			i = i + len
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
		if (i == 1 or prev:match("%s")) and tag_char_len(line, i + 1) > 0 then
			local j = i + 1
			while true do
				local len = tag_char_len(line, j)
				if len == 0 then
					break
				end
				j = j + len
			end
			local tag = line:sub(i + 1, j - 1)
			if valid_tag(tag) then
				tags[#tags + 1] = { tag = vim.fn.tolower(tag), start = i, stop = j - 1 }
			end
			init = j
		else
			init = i + 1
		end
	end
	return tags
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
	local quoted = (quote == '"' or quote == "'") and text:sub(-1) == quote
	if quoted then
		text = text:sub(2, -2)
		s = s + 1
		e = e - 1
	end
	if text:sub(1, 1) == "#" then
		-- Unquoted hashes start a YAML comment, not a tag value.
		if not quoted then
			return nil
		end
		text = text:sub(2)
	end
	if text == "" or text:find("%s") or not valid_tag(text) then
		return nil
	end
	local i = 1
	while i <= #text do
		local len = tag_char_len(text, i)
		if len == 0 then
			return nil
		end
		i = i + len
	end
	return vim.fn.tolower(text), s, e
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

---Find tags in one line, ignoring inline code spans and escapes. Use the
---block helpers for comments and fenced/indented code.
---@param line string
---@return { tag: string, start: integer, stop: integer }[]
function M.line_tags(line)
	return inline_tags(markdown.blank_inline(line))
end

---Extract all tag occurrences from a markdown buffer/file.
local function lines_tags(lines, file)
	local out = {}
	local fm_end = markdown.frontmatter_end(lines)

	for _, tag in ipairs(frontmatter_tags(lines, fm_end)) do
		tag.file = file
		tag.text = lines[tag.lnum]
		out[#out + 1] = tag
	end

	local block = markdown.block_lines(lines, fm_end + 1)
	for i = fm_end + 1, #lines do
		local line = block[i]
		if line then
			for _, tag in ipairs(inline_tags(line)) do
				tag.lnum = i
				tag.file = file
				tag.source = "inline"
				tag.text = lines[i]
				out[#out + 1] = tag
			end
		end
	end
	return out
end

---Read and parse one note. Returns nil when the file cannot be read.
---@param file string
---@return table[]?
function M.file_tags(file)
	local ok, lines = pcall(vim.fn.readfile, file)
	if not ok or not lines then
		return nil
	end
	local parsed, refs = pcall(lines_tags, lines, file)
	if not parsed then
		return nil
	end
	return refs
end

---Build the tag index for a wiki root.
---Kept for callers of the old parser API; the implementation lives in the
---cached index module.
---@param root string
---@return table<string, { tag: string, refs: table[], files: table<string, number> }>
function M.build_index(root)
	return require("paperwiki.tags.index").build_index(root)
end

---Build the tag index in small slices so the picker can stay responsive.
---@param root string
---@param cb fun(index: table)
---@param cancelled? fun(): boolean
function M.build_index_async(root, cb, cancelled)
	return require("paperwiki.tags.index").build_index_async(root, cb, cancelled)
end

---Return the tag name under the cursor, if any.
function M.tag_at_cursor()
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	col = col + 1
	local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
	local fm_end = markdown.frontmatter_end(lines)

	if row <= fm_end then
		for _, tag in ipairs(frontmatter_tags(lines, fm_end)) do
			if tag.lnum == row and col >= tag.start and col <= tag.stop then
				return tag.tag
			end
		end
		return
	end

	-- Only the current line is parsed; walk the block state up to it without
	-- scanning the rest of the buffer.
	local line = markdown.block_line(lines, row, fm_end + 1)
	if not line then
		return
	end

	for _, tag in ipairs(inline_tags(line)) do
		if col >= tag.start and col <= tag.stop then
			return tag.tag
		end
	end
end

return M
