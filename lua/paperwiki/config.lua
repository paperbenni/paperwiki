-- Configuration for paperwiki.
--
-- All values are defaults. Call `require("paperwiki").setup(opts)` to
-- override them; nested tables are merged.
local M = {}

local defaults = {
	-- Root folder containing markdown notes. `~` is expanded.
	wiki_root = "~/wiki",

	daily = {
		dir = "diary",
		range = 14, -- ±N days in the daily picker
	},

	tags = {
		-- Persist the parsed index and reuse it while notes are unchanged.
		cache = true,
		-- Defaults to stdpath("cache") .. "/paperwiki/tags-<root hash>.json".
		cache_path = nil,
		-- Tag usage/frecency state. Defaults to
		-- stdpath("state") .. "/paperwiki-tags.json".
		usage_path = nil,
		half_life_days = 14,
		ranking = {
			usage = 2.5,
			notes = 1.0,
		},
		preview = {
			context = 2,
			max_files = 25,
			max_matches = 40,
			max_per_file = 5,
			max_bytes = 2 * 1024 * 1024,
			max_line = 400,
		},
	},
}

local options = vim.deepcopy(defaults)
local resolved_root

function M.setup(opts)
	options = vim.tbl_deep_extend("force", options, opts or {})
	resolved_root = nil
end

function M.get()
	return options
end

function M.root()
	if resolved_root then
		return resolved_root
	end
	local root = options.wiki_root
	if type(root) ~= "string" or root == "" then
		root = defaults.wiki_root
	end
	local expanded = vim.fn.expand(root)
	resolved_root = vim.fs.normalize(vim.fn.fnamemodify(expanded, ":p")):gsub("/+$", "")
	return resolved_root
end

function M.diary_dir()
	return M.root() .. "/" .. options.daily.dir
end

---Make a path relative to the wiki root (or the supplied root).
---@param path string
---@param root? string
---@return string
function M.relative(path, root)
	local prefix = (root or M.root()) .. "/"
	if path:sub(1, #prefix) == prefix then
		return path:sub(#prefix + 1)
	end
	return path
end

---Whether a filesystem path is inside the wiki root.
---@param path string
---@return boolean
function M.contains(path)
	local root = M.root()
	path = vim.fs.normalize(path)
	return path == root or path:sub(1, #root + 1) == root .. "/"
end

return M
