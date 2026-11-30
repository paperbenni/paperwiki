-- Tags picker, ordered by frecency and note count.

local config = require("paperwiki.config")
local parser = require("paperwiki.tags.parser")
local usage = require("paperwiki.tags.usage")
local preview = require("paperwiki.tags.preview")
local references = require("paperwiki.tags.references")

local M = {}

---List all tags in the wiki, ordered by frecency and note count.
function M.show()
	local cfg = config.get().tags
	local root = config.root()
	local index = parser.build_index(root)
	local now = os.time()
	local usage_snapshot = usage.snapshot(now)

	local rows = {}
	for tag, entry in pairs(index) do
		local notes = vim.tbl_count(entry.files)
		local used = usage_snapshot[tag]
		local score = used and used.score or 0
		local rank = cfg.ranking.usage * math.log(1 + score) + cfg.ranking.notes * math.log(1 + notes)
		rows[#rows + 1] = { tag = tag, notes = notes, rank = rank, usage = used }
	end
	table.sort(rows, function(a, b)
		if a.rank ~= b.rank then
			return a.rank > b.rank
		end
		if a.notes ~= b.notes then
			return a.notes > b.notes
		end
		local a_last = a.usage and a.usage.last or 0
		local b_last = b.usage and b.usage.last or 0
		if a_last ~= b_last then
			return a_last > b_last
		end
		return a.tag < b.tag
	end)

	local width = 0
	for _, row in ipairs(rows) do
		width = math.max(width, #row.tag)
	end

	local fzf = require("fzf-lua")
	local entries = {}
	for _, row in ipairs(rows) do
		local notes = ("%d note%s"):format(row.notes, row.notes == 1 and "" or "s")
		if row.usage and row.usage.last then
			notes = notes .. (" · used %s"):format(usage.relative_age(row.usage.last, now))
		end
		entries[#entries + 1] = ("#%s%s%s\t%s"):format(
			row.tag,
			string.rep(" ", width - #row.tag + 2),
			fzf.utils.ansi_codes.grey(notes),
			row.tag
		)
	end

	fzf.fzf_exec(entries, {
		prompt = "Tags> ",
		winopts = { title = (" Wiki tags (%d) "):format(#entries) },
		previewer = {
			_ctor = function()
				return preview.make_previewer(index, usage_snapshot, now)
			end,
		},
		fzf_opts = {
			["--delimiter"] = "\t",
			["--with-nth"] = "1",
			["--no-sort"] = true,
		},
		actions = {
			["enter"] = function(selected)
				local tag = selected[1] and selected[1]:match("\t([^\t]+)$")
				if tag then
					references.show(tag, index)
				end
			end,
		},
	})
end

return M
