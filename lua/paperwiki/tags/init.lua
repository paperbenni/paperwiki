-- Tag API for paperwiki.
local M = {}

local parser = require("paperwiki.tags.parser")
local list = require("paperwiki.tags.list")
local references = require("paperwiki.tags.references")

M.tag_at_cursor = parser.tag_at_cursor
M.tags = list.show
M.tag_references = references.show

return M
