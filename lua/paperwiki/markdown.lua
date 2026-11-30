-- Small markdown scanning helpers shared by tags and links.
local M = {}

---Whether a line opens or closes a fenced code block.
---@param line string
---@return boolean
function M.is_fence(line)
	return line:match("^%s*```") ~= nil or line:match("^%s*~~~") ~= nil
end

---Index of the closing `---`/`...` frontmatter line, or 0 if there is none.
---@param lines string[]
---@return integer
function M.frontmatter_end(lines)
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

---Replace inline code spans with NUL bytes so their contents are ignored.
---The length is preserved so column positions stay valid.
---@param line string
---@return string
function M.blank_inline_code(line)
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

return M
