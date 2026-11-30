-- fzf-lua pickers for notes, full-text search, and daily notes.
local config = require("paperwiki.config")
local daily = require("paperwiki.daily")

local M = {}

---Fuzzy-find a note in the wiki.
function M.quick_switch()
	require("fzf-lua").files({
		cwd = config.root(),
		hidden = false,
		-- Keep the preview visible while typing, but skip treesitter syntax
		-- highlighting (the expensive part). File contents are still shown as
		-- plain text, so typing never freezes even on huge/long-line notes.
		-- (Must be passed via `previewer`, since top-level `syntax` is not
		-- merged into the previewer opts.)
		previewer = { syntax = false },
		rg_opts = [[--color=never --files -g "*.md" -g "!.git"]],
		fd_opts = [[--color=never --type f --type l --exclude .git --exclude .jj --extension md]],
		find_opts = [[-type f -name '*.md' ! -path '*/.git/*' ! -path '*/.jj/*']],
		prompt = "Wiki notes> ",
		winopts = { title = " Wiki notes " },
	})
end

---Search the text of all wiki notes.
function M.search()
	require("fzf-lua").live_grep({
		cwd = config.root(),
		hidden = false,
		rg_opts = [[--column --line-number --no-heading --color=always --smart-case --max-columns=4096 -g "*.md" -e]],
		grep_opts = [[--perl-regexp --binary-files=without-match --line-number --recursive --color=always --include="*.md" -e]],
		prompt = "Search wiki> ",
		winopts = { title = " Search wiki " },
	})
end

---Pick a daily note from the previous/next N days.
function M.dailies()
	local range = config.get().daily.range
	local now = os.date("*t")
	now.hour, now.min, now.sec = 12, 0, 0

	local fzf = require("fzf-lua")
	local entries = {}
	local today_index = 1
	for offset = range, -range, -1 do
		local ts = os.time({ year = now.year, month = now.month, day = now.day + offset, hour = 12 })
		local date = os.date("%Y-%m-%d", ts)
		local path = daily.daily_path(date)
		local exists = vim.uv.fs_stat(path) ~= nil

		local suffix = ""
		if offset == 0 then
			suffix = "  (today)"
			today_index = #entries + 1
		elseif offset == -1 then
			suffix = "  (yesterday)"
		elseif offset == 1 then
			suffix = "  (tomorrow)"
		end

		local marker = exists and fzf.utils.ansi_from_hl("DiagnosticOk", "✓") or fzf.utils.ansi_codes.grey("○")
		local text = date .. "  " .. os.date("%a", ts) .. suffix
		entries[#entries + 1] = marker .. " " .. text .. "\t" .. date
	end

	fzf.fzf_exec(entries, {
		prompt = "Daily> ",
		winopts = { title = (" Daily notes (±%d days) · ctrl-g calendar "):format(range) },
		fzf_opts = {
			["--delimiter"] = "\t",
			["--with-nth"] = "1",
			["--no-sort"] = true,
			["--scroll-off"] = 10,
			["--sync"] = true,
		},
		keymap = { fzf = { start = ("pos(%d)"):format(today_index) } },
		previewer = {
			_ctor = function()
				local previewer = require("fzf-lua.previewer.builtin").buffer_or_file:extend()
				function previewer:parse_entry(entry_str)
					local date = entry_str:match("\t(%d%d%d%d%-%d%d%-%d%d)$")
					if not date then
						return { content = { { { "No preview available.", "Error" } } } }
					end
					local path = daily.daily_path(date)
					if vim.uv.fs_stat(path) then
						return self:entry_to_file(path)
					end
					return {
						content = {
							{ { "This daily note has not been created yet.", "Comment" } },
							"",
							{ { "Press <CR> to create it.", "Comment" } },
						},
					}
				end
				return previewer
			end,
		},
		actions = {
			["ctrl-g"] = function(selected)
				local date = selected[1] and selected[1]:match("\t(%d%d%d%d%-%d%d%-%d%d)$")
				if date then
					require("paperwiki.calendar").open(date)
				end
			end,
			["enter"] = function(selected)
				local date = selected[1] and selected[1]:match("\t(%d%d%d%d%-%d%d%-%d%d)$")
				if date then
					daily.open_daily(date)
				end
			end,
		},
	})
end

return M
