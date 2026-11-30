-- paperwiki: a plain-folder markdown wiki with fzf-lua pickers.
local config = require("paperwiki.config")
local tags = require("paperwiki.tags")
local links = require("paperwiki.links")
local daily = require("paperwiki.daily")
local pickers = require("paperwiki.pickers")
local calendar = require("paperwiki.calendar")
local list = require("paperwiki.list")
local commands = require("paperwiki.commands")

local M = {}

---Configure paperwiki. Safe to call more than once.
---@param opts? table
function M.setup(opts)
	config.setup(opts)
	calendar.setup()
	links.setup()
	commands.setup()
end

-- Tags
M.tag_at_cursor = tags.tag_at_cursor
M.tags = tags.tags
M.tag_references = tags.tag_references

-- Links
M.url_at_cursor = links.url_at_cursor
M.open_file_url = links.open_file_url
M.open_url = links.open_url
M.open_url_at_cursor = links.open_url_at_cursor
M.next_link = links.next_link
M.prev_link = links.prev_link

-- Daily notes
M.open_daily = daily.open_daily
M.daily_path = daily.daily_path
M.daily_dates = daily.daily_dates

-- Pickers
M.quick_switch = pickers.quick_switch
M.search = pickers.search
M.dailies = pickers.dailies

-- Calendar
M.calendar = calendar

-- Markdown lists
M.toggle_list_item = list.toggle_list_item

return M
