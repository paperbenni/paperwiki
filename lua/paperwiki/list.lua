-- Markdown list/checkbox toggling.
local markdown = require("paperwiki.markdown")

local M = {}

---Split leading blockquote markers from a list line.
---@param line string
---@return string prefix
---@return string body
local function split_blockquote(line)
	local prefix = ""
	while true do
		local marker, rest = line:match("^(%s*>%s*)(.*)$")
		if not marker then
			return prefix, line
		end
		prefix = prefix .. marker
		line = rest
	end
end

---Toggle one markdown list line.
---@param line string
---@return string? new_line nil when the line is not a supported list item
local function toggle_line(line)
	local prefix, body = split_blockquote(line)
	if markdown.is_thematic_break(body) then
		return nil
	end

	local indent, bullet, rest = body:match("^(%s*)([%-%*%+]%s+)(.*)$")
	if not indent then
		indent, bullet, rest = body:match("^(%s*)(%d+[%.%)]%s+)(.*)$")
	end
	if not indent then
		return nil
	end

	local box, gap, text = rest:match("^(%[[ xX%-]%])(%s*)(.*)$")
	if not box then
		-- Leave unsupported task markers such as `[!]`, `[>]`, or `[]`
		-- alone instead of prefixing a second checkbox.
		if rest:match("^%[[^%]]*%]%s") or rest:match("^%[[^%]]*%]$") then
			return nil
		end
		return prefix .. indent .. bullet .. "[ ] " .. rest
	end

	local state = box:sub(2, 2)
	local new_state = (state == "x" or state == "X") and " " or "X"
	return prefix .. indent .. bullet .. "[" .. new_state .. "]" .. gap .. text
end

---Toggle markdown checkboxes on a line range.
---
---A plain list item gets `[ ]`; unchecked items become `[X]`; checked items
---become `[ ]`. `[-]` becomes `[X]`, matching Vimwiki's toggle behavior.
---Thematic breaks, frontmatter, fenced/indented code, and HTML comments are
---left untouched.
---@param line1? integer first line (defaults to the cursor line)
---@param line2? integer last line (defaults to line1)
---@return boolean changed
function M.toggle_list_item(line1, line2)
	line1 = line1 or vim.api.nvim_win_get_cursor(0)[1]
	line2 = line2 or line1
	if line1 > line2 then
		line1, line2 = line2, line1
	end

	local all = vim.api.nvim_buf_get_lines(0, 0, -1, false)
	line1 = math.max(1, line1)
	line2 = math.min(#all, line2)
	if line1 > line2 then
		return false
	end

	local fm_end = markdown.frontmatter_end(all)
	local block = markdown.block_lines(all, fm_end + 1, line2)
	local changed = false
	local lines = vim.api.nvim_buf_get_lines(0, line1 - 1, line2, false)
	for i, line in ipairs(lines) do
		local lnum = line1 + i - 1
		if lnum > fm_end and block[lnum] then
			local new_line = toggle_line(line)
			if new_line then
				lines[i] = new_line
				changed = true
			end
		end
	end
	if changed then
		vim.api.nvim_buf_set_lines(0, line1 - 1, line2, false, lines)
	end
	return changed
end

return M
