-- A single :PaperWiki command with subcommands, modeled on lazy.nvim's :Lazy.
-- The only mapping installed by the plugin remains the buffer-local <Tab>
-- link navigation.
local calendar = require("paperwiki.calendar")
local daily = require("paperwiki.daily")
local list = require("paperwiki.list")
local pickers = require("paperwiki.pickers")
local tags = require("paperwiki.tags")

local M = {}

local function notify(message, level)
	vim.notify("PaperWiki: " .. message, level or vim.log.levels.ERROR)
end

local function first_arg(args)
	return args[1] and vim.trim(args[1]) or ""
end

---Subcommands. Each receives the whitespace-separated arguments after the
---subcommand and the user-command opts (for the range).
M.commands = {
	notes = function()
		pickers.quick_switch()
	end,
	search = function()
		pickers.search()
	end,
	tags = function()
		tags.tags()
	end,
	tag = function(args)
		local tag = first_arg(args)
		if tag == "" then
			tag = tags.tag_at_cursor()
		end
		if not tag then
			notify("no tag given and none under the cursor")
			return
		end
		tags.tag_references(tag)
	end,
	dailies = function()
		pickers.dailies()
	end,
	daily = function(args)
		local date = first_arg(args)
		if date == "" then
			date = nil
		elseif not daily.valid_date(date) then
			notify("daily note date must be YYYY-MM-DD", vim.log.levels.WARN)
			return
		end
		daily.open_daily(date)
	end,
	calendar = function(args)
		local date = first_arg(args)
		calendar.open(date ~= "" and date or nil)
	end,
	toggle = function(_, opts)
		list.toggle_list_item(opts.line1, opts.line2)
	end,
	help = function()
		if not pcall(vim.cmd, "help paperwiki-commands") then
			notify("run :help paperwiki for documentation", vim.log.levels.INFO)
		end
	end,
}

local function parse(args)
	local parts = vim.split(vim.trim(args), "%s+")
	if parts[1] == "" then
		return "notes", {}
	end
	local sub = parts[1]:lower()
	local rest = {}
	for i = 2, #parts do
		rest[#rest + 1] = parts[i]
	end
	return sub, rest
end

local function names()
	local list = vim.tbl_keys(M.commands)
	table.sort(list)
	return list
end

local function complete(_, line)
	local trailing = line:match("%s$") ~= nil
	local parts = vim.split(vim.trim(line), "%s+")
	if #parts <= 1 then
		return names()
	end
	if #parts == 2 and not trailing then
		local prefix = parts[2] or ""
		return vim.tbl_filter(function(name)
			return name:find(prefix, 1, true) == 1
		end, names())
	end
	return {}
end

---Register the :PaperWiki command. Safe to call more than once.
function M.setup()
	vim.api.nvim_create_user_command("PaperWiki", function(opts)
		local sub, args = parse(opts.args or "")
		local command = M.commands[sub]
		if not command then
			notify(("unknown subcommand '%s'; try :PaperWiki help"):format(sub))
			return
		end
		command(args, opts)
	end, {
		bar = true,
		nargs = "*",
		range = true,
		desc = "PaperWiki commands",
		complete = complete,
		force = true,
	})
end

return M
