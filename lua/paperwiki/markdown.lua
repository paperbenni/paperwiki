-- Small markdown scanning helpers shared by tags, links, and list toggling.
local M = {}

local BOM = "\239\187\191"

---Return the opening fence for a line, if it starts a fenced code block.
---@param line string
---@return { char: string, len: integer }?
function M.fence_open(line)
	local indent = line:match("^([ ]*)")
	if #indent > 3 then
		return nil
	end
	local first = line:sub(#indent + 1, #indent + 1)
	if first ~= "`" and first ~= "~" then
		return nil
	end
	local marker, info = line:match("^[ ]*(" .. first .. "+)(.*)$")
	if not marker or #marker < 3 then
		return nil
	end
	if first == "`" and info:find("`", 1, true) then
		return nil
	end
	return { char = first, len = #marker }
end

---Whether a line closes the given fence. Closing fences need the same marker
---character, at least as many characters, and nothing but whitespace after it.
---@param line string
---@param fence { char: string, len: integer }
---@return boolean
function M.fence_closes(line, fence)
	local indent, marker, rest = line:match("^([ ]*)(" .. fence.char .. "+)(.*)$")
	if not indent or #indent > 3 or #marker < fence.len then
		return false
	end
	return rest:match("^%s*$") ~= nil
end

---Whether a line starts a fenced code block.
---@param line string
---@return boolean
function M.is_fence(line)
	return M.fence_open(line) ~= nil
end

---Index of the closing `---`/`...` frontmatter line, or 0 if there is none.
---A leading `---` is only treated as frontmatter when the block looks like YAML
---(at least one key), so a document that starts with a horizontal rule is not
---swallowed up to its next rule.
---@param lines string[]
---@return integer
function M.frontmatter_end(lines)
	local first = (lines[1] or ""):gsub("^" .. BOM, "")
	if not first:match("^%-%-%-%s*$") then
		return 0
	end
	local has_key = false
	for i = 2, #lines do
		local line = lines[i]
		if line:match("^%-%-%-%s*$") or line:match("^%.%.%.%s*$") then
			return has_key and i or 0
		end
		if line:match([[^%s*["']?[%w_-]+["']?%s*:]]) then
			has_key = true
		end
	end
	return 0
end

---Replace an escaped character with NULs, preserving byte positions.
---@param line string
---@return string
function M.blank_escapes(line)
	if not line:find("\\", 1, true) then
		return line
	end
	local out = {}
	local i = 1
	while i <= #line do
		if line:sub(i, i) == "\\" and i < #line then
			out[#out + 1] = "\0\0"
			i = i + 2
		else
			out[#out + 1] = line:sub(i, i)
			i = i + 1
		end
	end
	return table.concat(out)
end

---Replace inline code spans with NUL bytes so their contents are ignored.
---The length is preserved so column positions stay valid.
---@param line string
---@return string
function M.blank_inline_code(line)
	if not line:find("`", 1, true) then
		return line
	end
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

---Mask inline code and escapes on one line.
---@param line string
---@return string
function M.blank_inline(line)
	if not line:find("\\", 1, true) and not line:find("`", 1, true) then
		return line
	end
	return M.blank_inline_code(M.blank_escapes(line))
end

---Replace HTML comments with NULs, preserving byte positions. Multi-line
---comments are tracked through the returned state.
---@param line string
---@param in_comment boolean
---@return string masked
---@return boolean in_comment
function M.blank_html_comments(line, in_comment)
	if not in_comment and not line:find("<!--", 1, true) then
		return line, false
	end
	local out = {}
	local i, n = 1, #line
	local open = in_comment
	while i <= n do
		if open then
			local _, close_end = line:find("-->", i, true)
			if not close_end then
				out[#out + 1] = string.rep("\0", n - i + 1)
				return table.concat(out), true
			end
			out[#out + 1] = string.rep("\0", close_end - i + 1)
			i = close_end + 1
			open = false
		else
			local open_start = line:find("<!--", i, true)
			if not open_start then
				out[#out + 1] = line:sub(i)
				break
			end
			if open_start > i then
				out[#out + 1] = line:sub(i, open_start - 1)
			end
			local _, close_end = line:find("-->", open_start + 4, true)
			if not close_end then
				out[#out + 1] = string.rep("\0", n - open_start + 1)
				return table.concat(out), true
			end
			out[#out + 1] = string.rep("\0", close_end - open_start + 1)
			i = close_end + 1
		end
	end
	return table.concat(out), open
end

local function starts_nested_block(rest)
	rest = rest:match("^[ \t]*(.*)$") or rest
	return rest:match("^[-+*]%s") ~= nil or rest:match("^%d+[.)]%s") ~= nil or rest:match("^>") ~= nil
end

---Whether a line is an indented code block. Indented list and blockquote
---content is deliberately left alone so nested notes keep their tags.
---@param line string
---@return boolean
function M.is_indented_code(line)
	local first = line:sub(1, 1)
	if first ~= " " and first ~= "\t" then
		return false
	end
	local spaces = line:match("^( +)")
	if spaces and #spaces >= 4 then
		return not starts_nested_block(line:sub(#spaces + 1))
	end
	if first == "\t" then
		return not starts_nested_block(line:sub(2))
	end
	return false
end

---Whether a line is a thematic break (`---`, `* * *`, ...).
---@param line string
---@return boolean
function M.is_thematic_break(line)
	local indent = line:match("^%s*") or ""
	if #indent > 3 then
		return false
	end
	local stripped = line:gsub("[ \t]", "")
	if #stripped < 3 then
		return false
	end
	return stripped:match("^%-+$") ~= nil or stripped:match("^%*+$") ~= nil or stripped:match("^_+$") ~= nil
end

---Whether a line defines a markdown link reference rather than displaying a
---link (`[label]: destination`).
---@param line string
---@return boolean
function M.is_link_reference_definition(line)
	return line:match("^%s*%[.-%]:%s*%S") ~= nil
end

---Walk source lines and return each parseable line with inline code, escapes,
---HTML comments, fenced code blocks, and indented code blocks masked or
---removed. `nil` means the line is entirely code/comment/fence.
local function scan_blocks(lines, first, last, visit)
	local fence, in_comment = nil, false
	for i = first, last do
		local line = lines[i] or ""
		local masked
		if fence then
			if M.fence_closes(line, fence) then
				fence = nil
			end
		elseif in_comment then
			local rest, still = M.blank_html_comments(line, true)
			in_comment = still
			if not still and not M.is_indented_code(line) then
				masked = M.blank_inline_code(rest)
			end
		else
			local open = M.fence_open(line)
			if open then
				fence = open
			else
				local inline = M.blank_inline(line)
				local comment_masked, still = M.blank_html_comments(inline, false)
				in_comment = still
				if not still and not M.is_indented_code(line) then
					masked = comment_masked
				end
			end
		end
		visit(i, masked)
	end
end

---Return masked lines keyed by source line number. Missing lines are fenced
---code, indented code, or HTML comments.
---@param lines string[]
---@param first? integer
---@param last? integer
---@return table<integer, string>
function M.block_lines(lines, first, last)
	local result = {}
	scan_blocks(lines, first or 1, last or #lines, function(i, line)
		if line then
			result[i] = line
		end
	end)
	return result
end

---Return the masked text for one line, scanning from `first` to preserve state.
---Returns nil when the line is code or a comment.
---@param lines string[]
---@param row integer
---@param first? integer
---@return string?
function M.block_line(lines, row, first)
	local result
	scan_blocks(lines, first or 1, row, function(i, line)
		if i == row then
			result = line
		end
	end)
	return result
end

return M
