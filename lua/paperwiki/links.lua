-- URL and file link handling.

local config = require("paperwiki.config")
local markdown = require("paperwiki.markdown")
local tag_parser = require("paperwiki.tags.parser")

local M = {}

local URL_PATTERN = "[Hh][Tt][Tt][Pp][Ss]?://"
local FILE_URL_PATTERN = "[Ff][Ii][Ll][Ee]://"
local URL_STOP_CHARS = {
	["<"] = true,
	[">"] = true,
	['"'] = true,
	["'"] = true,
	["`"] = true,
	["|"] = true,
	["]"] = true,
	["}"] = true,
}

local function is_supported_url(url)
	return url:match("^" .. URL_PATTERN) ~= nil or url:match("^" .. FILE_URL_PATTERN) ~= nil
end

---Remove link decorations and sentence punctuation from a URL.
local function clean_url(url)
	url = vim.trim(url)
	url = url:gsub("^<", ""):gsub(">$", "")
	return (url:gsub("[%.,;:!?]+$", ""))
end

local function percent_decode(text)
	return (text:gsub("%%(%x%x)", function(hex)
		return string.char(tonumber(hex, 16))
	end))
end

local function is_link_node(node)
	local kind = node:type()
	return kind == "inline_link"
		or kind == "image"
		or kind == "shortcut_link"
		or kind == "full_reference_link"
		or kind == "collapsed_reference_link"
end

---Find a link at the cursor with treesitter. This handles cursor positions on
---the link text as well as on its destination. The boolean return value says
---whether the cursor is inside a link at all, so that an unsupported link
---destination (for example a regular wiki note link) is left to Mkdnflow.
local function treesitter_link_at_cursor(row, col)
	local ok, node = pcall(vim.treesitter.get_node, {
		bufnr = 0,
		pos = { row - 1, col },
		ignore_injections = false,
	})
	if not ok or not node then
		return nil, false, false
	end

	-- Do not turn URLs in code spans/blocks or YAML frontmatter into links.
	local code_types = {
		code_span = true,
		fenced_code_block = true,
		indented_code_block = true,
		code_fence_content = true,
		minus_metadata = true,
		plus_metadata = true,
	}
	local in_code = false
	local parent = node
	while parent do
		if code_types[parent:type()] then
			in_code = true
			break
		end
		parent = parent:parent()
	end

	local kind = node:type()
	if kind == "link_destination" or kind == "uri_autolink" then
		return clean_url(vim.treesitter.get_node_text(node, 0)), true, in_code
	end

	parent = node
	while parent do
		if is_link_node(parent) then
			-- Inline links and images have the destination as a direct child.
			for child in parent:iter_children() do
				if child:type() == "link_destination" then
					return clean_url(vim.treesitter.get_node_text(child, 0)), true, in_code
				end
			end

			-- Vimwiki links are parsed as shortcut links: [[url|title]]. The
			-- parser often gives us only the inner [url|title] part.
			if parent:type() == "shortcut_link" then
				local raw = vim.treesitter.get_node_text(parent, 0)
				local inner = raw:match("^%[%[(.*)%]%]$") or raw:match("^%[(.*)%]$")
				if inner then
					local url = clean_url(inner:match("^([^|]+)") or inner)
					if is_supported_url(url) then
						return url, true, in_code
					end
				end
			end
			return nil, true, in_code
		end
		if parent:type() == "inline" or parent:type() == "section" or parent:type() == "document" then
			break
		end
		parent = parent:parent()
	end
	return nil, false, in_code
end

local function next_url_start(line, init)
	local http = line:find(URL_PATTERN, init)
	local file = line:find(FILE_URL_PATTERN, init)
	if http and file then
		return math.min(http, file)
	end
	return http or file
end

---Return the last byte of a bare URL starting at `start`.
---This is the single boundary policy shared by opening and navigation.
local function bare_url_span(line, start)
	local i, depth = start, 0
	while i <= #line do
		local char = line:sub(i, i)
		if char:match("%s") then
			break
		elseif char == "(" then
			depth = depth + 1
		elseif char == ")" then
			if depth == 0 then
				break
			end
			depth = depth - 1
		elseif URL_STOP_CHARS[char] then
			break
		end
		i = i + 1
	end
	return i - 1
end

---Find a bare URL under the cursor. `col` is a 1-based byte column.
local function bare_url_at_cursor(line, col)
	local init = 1
	while true do
		local start = next_url_start(line, init)
		if not start then
			return nil
		end

		local url = clean_url(line:sub(start, bare_url_span(line, start)))
		if url ~= "" and col >= start and col <= start + #url - 1 then
			return url
		end
		init = start + 1
	end
end

---Return the supported URL under the cursor, if any.
---@return string|nil
function M.url_at_cursor()
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	local current = vim.api.nvim_get_current_line()

	-- Cheap path for the overwhelmingly common case: Enter on a line without
	-- any supported URL never needs buffer scanning or a treesitter lookup.
	if not current:find(URL_PATTERN, 1) and not current:find(FILE_URL_PATTERN, 1) then
		return nil
	end

	local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
	local fm_end = markdown.frontmatter_end(lines)
	if row <= fm_end then
		return nil
	end
	local line = markdown.block_line(lines, row, fm_end + 1)
	if not line then
		return nil
	end
	if markdown.is_link_reference_definition(line) then
		return nil
	end
	if line:sub(col + 1, col + 1) == "\0" then
		return nil
	end

	local ok, ts_url, ts_in_link, ts_in_code = pcall(treesitter_link_at_cursor, row, col)
	if ok and ts_in_code then
		return nil
	end
	if ok then
		if ts_url and is_supported_url(ts_url) then
			return ts_url
		end
		if ts_in_link then
			-- The cursor is on a real link, but not a URL link. Let Mkdnflow
			-- follow it instead of mistaking URL text inside the link for one.
			return nil
		end
	end

	local url = bare_url_at_cursor(line, col + 1)
	if url and is_supported_url(url) then
		return url
	end
end

---Parse a file:// URL. Returns the local path and an optional fragment.
local function file_url_target(url)
	local rest = url:match("^" .. FILE_URL_PATTERN .. "(.*)$")
	if not rest then
		return nil, "not a file URL"
	end

	local fragment
	local hash = rest:find("#", 1, true)
	if hash then
		fragment = rest:sub(hash + 1)
		rest = rest:sub(1, hash - 1)
	end
	local query = rest:find("?", 1, true)
	if query then
		rest = rest:sub(1, query - 1)
	end

	-- file:///path has an empty authority; file://localhost/path is local too.
	if rest:sub(1, 1) ~= "/" then
		local authority, path = rest:match("^([^/]*)(/.*)$")
		if not authority then
			return nil, "invalid file URL"
		end
		if authority ~= "" and authority:lower() ~= "localhost" then
			return nil, "remote file URLs are not supported"
		end
		rest = path
	end

	local path = percent_decode(rest)
	if path == "" then
		return nil, "empty file URL path"
	end
	if path:sub(1, 1) ~= "/" then
		local current = vim.api.nvim_buf_get_name(0)
		local base = current ~= "" and vim.fs.dirname(current) or vim.fn.getcwd()
		path = vim.fs.joinpath(base, path)
	end
	return vim.fs.normalize(path), fragment
end

---Get the line number from fragments such as #L47, #L47-L170 or #line=47.
local function fragment_line(fragment)
	if not fragment or fragment == "" then
		return nil
	end
	fragment = percent_decode(fragment)
	local start = fragment:match("^[Ll](%d+)") or fragment:match("^[Ll][Ii][Nn][Ee]=(%d+)") or fragment:match("^(%d+)")
	return start and tonumber(start) or nil
end

---Open a file:// URL in the current window, honoring #Lnn line anchors.
function M.open_file_url(url)
	local path, fragment = file_url_target(url)
	if not path then
		vim.notify("PaperWiki: " .. (fragment or "invalid file URL"), vim.log.levels.ERROR)
		return
	end

	local stat = vim.uv.fs_stat(path)
	if not stat then
		vim.notify("PaperWiki: file not found: " .. path, vim.log.levels.ERROR)
		return
	end
	if stat.type == "directory" then
		vim.notify("PaperWiki: not a file: " .. path, vim.log.levels.ERROR)
		return
	end

	local current = vim.api.nvim_buf_get_name(0)
	if current == "" or vim.fs.normalize(current) ~= path then
		vim.cmd.edit(vim.fn.fnameescape(path))
	end

	local line = fragment_line(fragment)
	if line then
		line = math.max(1, math.min(line, vim.api.nvim_buf_line_count(0)))
		vim.api.nvim_win_set_cursor(0, { line, 0 })
		vim.cmd("normal! zz")
	end
end

---Open a supported URL. http(s) URLs go to the system handler; file:// URLs
---are opened as buffers so their line anchors work.
---@param url string
function M.open_url(url)
	if url:match("^" .. FILE_URL_PATTERN) then
		M.open_file_url(url)
		return
	end

	local ok, result, err = pcall(vim.ui.open, url)
	if not ok then
		vim.notify("PaperWiki: could not open link: " .. tostring(result), vim.log.levels.ERROR)
	elseif err then
		vim.notify("PaperWiki: could not open link: " .. err, vim.log.levels.ERROR)
	end
end

---Open the URL under the cursor. Returns true when a link was handled, so the
---Enter mapping can leave normal Enter behavior untouched otherwise.
---@return boolean
function M.open_url_at_cursor()
	local url = M.url_at_cursor()
	if not url then
		return false
	end
	M.open_url(url)
	return true
end

-- Link navigation -----------------------------------------------------------

-- Navigation only needs link starts, so it uses this line scanner. Opening
-- uses treesitter to resolve destinations. Bare URL boundaries are shared
-- with bare_url_at_cursor() so the two paths cannot drift.
local LINK_PATTERNS = {
	"%!%[.-%]%b()", -- ![alt](image)
	"%[%[.-%]%]", -- [[wiki link]]
	"%[.-%]%b()", -- [text](destination)
	"%[.-%]%[.-%]", -- [text][reference]
	"<[%w+.-]+://[^>]+>", -- <https://autolink>
	-- Bare URLs use next_url_start()/bare_url_span(), the same policy as
	-- opening links, so navigation and <CR> cannot drift apart.
}

---Find link starts on one line. The caller has already masked code, comments,
---and escapes via markdown.block_lines().
---@param line string
---@return { start: integer, stop: integer }[]
local function line_links(line)
	if markdown.is_link_reference_definition(line) then
		return {}
	end
	local found = {}
	for _, pattern in ipairs(LINK_PATTERNS) do
		local init = 1
		while true do
			local first, last = line:find(pattern, init)
			if not first then
				break
			end
			found[#found + 1] = { start = first, stop = last }
			init = last + 1
		end
	end

	local init = 1
	while true do
		local start = next_url_start(line, init)
		if not start then
			break
		end
		local stop = bare_url_span(line, start)
		found[#found + 1] = { start = start, stop = stop }
		init = math.max(start + 1, stop + 1)
	end

	for _, tag in ipairs(tag_parser.line_tags(line)) do
		found[#found + 1] = { start = tag.start, stop = tag.stop }
	end

	table.sort(found, function(a, b)
		if a.start ~= b.start then
			return a.start < b.start
		end
		return a.stop > b.stop
	end)

	-- A pattern can match inside another one (for example the `[alt](src)`
	-- part of an image). Keep the outermost match.
	local links, last_stop = {}, 0
	for _, span in ipairs(found) do
		if span.start > last_stop then
			links[#links + 1] = span
			last_stop = span.stop
		end
	end
	return links
end

---Collect link starts in buffer order, skipping frontmatter, code blocks, and
---HTML comments. The result is cached until the buffer changes, so repeated
---Tab presses stay fast in large notes.
---@param bufnr? integer
---@return { lnum: integer, col: integer }[]
local link_cache = { bufnr = nil, tick = nil, links = nil }
local function collect_links(bufnr)
	bufnr = (bufnr and bufnr ~= 0) and bufnr or vim.api.nvim_get_current_buf()
	local tick = vim.api.nvim_buf_get_changedtick(bufnr)
	if link_cache.bufnr == bufnr and link_cache.tick == tick then
		return link_cache.links
	end

	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	local fm_end = markdown.frontmatter_end(lines)
	local links = {}
	local block = markdown.block_lines(lines, fm_end + 1)
	for i = fm_end + 1, #lines do
		local line = block[i]
		if line then
			for _, span in ipairs(line_links(line)) do
				links[#links + 1] = { lnum = i, col = span.start }
			end
		end
	end
	link_cache = { bufnr = bufnr, tick = tick, links = links }
	return links
end

---Move the cursor to the next/previous link, wrapping at the ends.
---@param direction integer 1 for forward, -1 for backward
---@return boolean moved
local function jump_link(direction)
	local links = collect_links(0)
	if #links == 0 then
		return false
	end

	local cursor = vim.api.nvim_win_get_cursor(0)
	local row, col = cursor[1], cursor[2] + 1
	local target
	if direction > 0 then
		for _, link in ipairs(links) do
			if link.lnum > row or (link.lnum == row and link.col > col) then
				target = link
				break
			end
		end
		target = target or links[1]
	else
		for i = #links, 1, -1 do
			local link = links[i]
			if link.lnum < row or (link.lnum == row and link.col < col) then
				target = link
				break
			end
		end
		target = target or links[#links]
	end

	vim.api.nvim_win_set_cursor(0, { target.lnum, target.col - 1 })
	return true
end

---Move to the next link in the current markdown buffer.
---@return boolean moved
function M.next_link()
	return jump_link(1)
end

---Move to the previous link in the current markdown buffer.
---@return boolean moved
function M.prev_link()
	return jump_link(-1)
end

---Install the wiki-markdown link/tag navigation mappings.
function M.setup()
	local group = vim.api.nvim_create_augroup("PaperWikiLinks", { clear = true })

	local function attach(buf)
		local path = vim.api.nvim_buf_get_name(buf)
		if path == "" or not config.contains(path) then
			return
		end
		vim.keymap.set("n", "<Tab>", function()
			M.next_link()
		end, { buffer = buf, desc = "Next wiki link or tag" })
		vim.keymap.set("n", "<S-Tab>", function()
			M.prev_link()
		end, { buffer = buf, desc = "Previous wiki link or tag" })
	end

	vim.api.nvim_create_autocmd("FileType", {
		group = group,
		pattern = "markdown",
		callback = function(args)
			attach(args.buf)
		end,
	})

	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "markdown" then
			attach(buf)
		end
	end
end

return M
