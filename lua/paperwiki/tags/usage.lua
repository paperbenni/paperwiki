-- Tag usage tracking (frecency).
--
-- Every deliberate tag open adds 1 to the tag's score. Scores halve every
-- `tags.half_life_days`, so recently used tags float up while old favourites
-- fade away.
local config = require("paperwiki.config")

local M = {}

local function half_life_seconds()
	return config.get().tags.half_life_days * 24 * 60 * 60
end

local function default_usage_path()
	return vim.fn.stdpath("state") .. "/paperwiki-tags.json"
end

local function usage_path()
	local override = config.get().tags.usage_path
	if type(override) == "string" and override ~= "" then
		return vim.fn.expand(override)
	end
	return default_usage_path()
end

local function load_tag_usage()
	local ok, contents = pcall(vim.fn.readfile, usage_path())
	if not ok or not contents or #contents == 0 then
		return { tags = {} }
	end
	local decoded, data = pcall(vim.json.decode, table.concat(contents, "\n"))
	if not decoded or type(data) ~= "table" then
		return { tags = {} }
	end
	if type(data.tags) ~= "table" then
		data.tags = {}
	end
	return data
end

local function decay_usage_score(score, elapsed)
	if type(score) ~= "number" or score <= 0 then
		return 0
	end
	if type(elapsed) ~= "number" or elapsed <= 0 then
		return score
	end
	return score * 0.5 ^ (elapsed / half_life_seconds())
end

---Return decayed scores and metadata for every tag seen so far.
---@param now integer
---@return table<string, { score: number, last: integer?, uses: integer }>
function M.snapshot(now)
	local data = load_tag_usage()
	local snapshot = {}
	for tag, entry in pairs(data.tags) do
		if type(entry) == "table" then
			local last = tonumber(entry.last)
			snapshot[tag] = {
				score = decay_usage_score(tonumber(entry.score), now - (last or now)),
				last = last,
				uses = tonumber(entry.uses) or 0,
			}
		end
	end
	return snapshot
end

---Persist atomically so an interrupted write cannot corrupt the usage file.
local function save_tag_usage(data)
	local path = usage_path()
	vim.fn.mkdir(vim.fs.dirname(path), "p")
	local ok, encoded = pcall(vim.json.encode, data)
	if not ok then
		return
	end
	local tmp = path .. ".tmp"
	local wrote, result = pcall(vim.fn.writefile, { encoded }, tmp)
	if not wrote or result ~= 0 then
		return
	end
	local renamed, rename_result = pcall(vim.uv.fs_rename, tmp, path)
	if renamed and rename_result then
		return
	end
	pcall(vim.fn.writefile, { encoded }, path)
	pcall(vim.fn.delete, tmp)
end

---Record one deliberate open of a tag.
---@param tag string
function M.record(tag)
	local data = load_tag_usage()
	local now = os.time()
	local entry = data.tags[tag]
	if not entry then
		entry = { score = 0, uses = 0 }
		data.tags[tag] = entry
	end
	entry.score = decay_usage_score(tonumber(entry.score), now - (tonumber(entry.last) or now)) + 1
	entry.uses = (tonumber(entry.uses) or 0) + 1
	entry.last = now
	data.version = 1
	save_tag_usage(data)
end

---Human-readable age for timestamps in seconds.
---@param timestamp integer
---@param now integer
---@return string
function M.relative_age(timestamp, now)
	local seconds = math.max(0, now - timestamp)
	if seconds < 60 then
		return "just now"
	elseif seconds < 3600 then
		return ("%dm ago"):format(math.floor(seconds / 60))
	elseif seconds < 86400 then
		return ("%dh ago"):format(math.floor(seconds / 3600))
	elseif seconds < 7 * 86400 then
		return ("%dd ago"):format(math.floor(seconds / 86400))
	elseif seconds < 30 * 86400 then
		return ("%dw ago"):format(math.floor(seconds / (7 * 86400)))
	elseif seconds < 365 * 86400 then
		return ("%dmo ago"):format(math.floor(seconds / (30 * 86400)))
	end
	return ("%dy ago"):format(math.floor(seconds / (365 * 86400)))
end

return M
