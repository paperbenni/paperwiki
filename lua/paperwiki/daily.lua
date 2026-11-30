-- Daily-note helpers.
local config = require("paperwiki.config")

local M = {}

---Open (and create, if needed) the daily note for a date.
---@param date? string Date in YYYY-MM-DD format, defaults to today.
function M.open_daily(date)
	date = date or os.date("%Y-%m-%d")
	local dir = config.diary_dir()
	vim.fn.mkdir(dir, "p")
	vim.cmd.edit(vim.fn.fnameescape(M.daily_path(date)))
end

---Path of the daily note for a date.
---@param date string
---@return string
function M.daily_path(date)
	return config.diary_dir() .. "/" .. date .. ".md"
end

---All daily notes on disk, sorted by date.
---@return string[]
function M.daily_dates()
	local dates = {}
	local dir = config.diary_dir()
	if vim.fn.isdirectory(dir) == 0 then
		return dates
	end
	for name, kind in vim.fs.dir(dir) do
		local date = name:match("^(%d%d%d%d%-%d%d%-%d%d)%.md$")
		if date and (kind == "file" or kind == "link") then
			dates[#dates + 1] = date
		end
	end
	table.sort(dates)
	return dates
end

return M
