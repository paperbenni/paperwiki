-- Markdown list/checkbox toggling.
local M = {}

---Toggle one markdown list line.
---@param line string
---@return string? new_line nil when the line is not a list item
local function toggle_line(line)
	local indent, bullet, rest = line:match("^(%s*)([%-%*%+]%s+)(.*)$")
	if not indent then
		indent, bullet, rest = line:match("^(%s*)(%d+[%.%)]%s+)(.*)$")
	end
	if not indent then
		return nil
	end

	local box, gap, text = rest:match("^(%[[ xX%-]%])(%s*)(.*)$")
	if not box then
		return indent .. bullet .. "[ ] " .. rest
	end

	local state = box:sub(2, 2)
	local new_state = (state == "x" or state == "X") and " " or "X"
	return indent .. bullet .. "[" .. new_state .. "]" .. gap .. text
end

---Toggle markdown checkboxes on a line range.
---
---A plain list item gets `[ ]`; unchecked items become `[X]`; checked items
---become `[ ]`. `[-]` becomes `[X]`, matching Vimwiki's toggle behavior.
---@param line1? integer first line (defaults to the cursor line)
---@param line2? integer last line (defaults to line1)
---@return boolean changed
function M.toggle_list_item(line1, line2)
	line1 = line1 or vim.api.nvim_win_get_cursor(0)[1]
	line2 = line2 or line1
	if line1 > line2 then
		line1, line2 = line2, line1
	end

	local lines = vim.api.nvim_buf_get_lines(0, line1 - 1, line2, false)
	local changed = false
	for i, line in ipairs(lines) do
		local new_line = toggle_line(line)
		if new_line then
			lines[i] = new_line
			changed = true
		end
	end
	if changed then
		vim.api.nvim_buf_set_lines(0, line1 - 1, line2, false, lines)
	end
	return changed
end

return M
