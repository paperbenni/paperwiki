-- Daily-note helpers.
local config = require("paperwiki.config")

local M = {}

---Parse a YYYY-MM-DD date into a local-noon timestamp.
---Returns nil for non-dates and impossible calendar dates.
---@param date string
---@return integer?
function M.parse_date(date)
	if type(date) ~= "string" then
		return nil
	end
	local year, month, day = date:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
	if not year then
		return nil
	end
	local ts = os.time({ year = tonumber(year), month = tonumber(month), day = tonumber(day), hour = 12 })
	return os.date("%Y-%m-%d", ts) == date and ts or nil
end

---Whether a string is a real calendar date in YYYY-MM-DD format.
---@param date string
---@return boolean
function M.valid_date(date)
	return M.parse_date(date) ~= nil
end

---Extract a validated daily date from a `YYYY-MM-DD.md` filename.
---@param name string
---@return string?
function M.date_from_filename(name)
	local date = name:match("^(%d%d%d%d%-%d%d%-%d%d)%.md$")
	return date and M.valid_date(date) and date or nil
end

---Open (and create, if needed) the daily note for a date.
---@param date? string Date in YYYY-MM-DD format, defaults to today.
---@return boolean opened
function M.open_daily(date)
	if date and not M.valid_date(date) then
		vim.notify("paperwiki: invalid daily date: " .. tostring(date), vim.log.levels.WARN)
		return false
	end
	date = date or os.date("%Y-%m-%d")
	local dir = config.diary_dir()
	vim.fn.mkdir(dir, "p")
	vim.cmd.edit(vim.fn.fnameescape(M.daily_path(date)))
	return true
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
		local date = M.date_from_filename(name)
		if date and (kind == "file" or kind == "link") then
			dates[#dates + 1] = date
		end
	end
	table.sort(dates)
	return dates
end

return M
