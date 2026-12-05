---@mod org.export.wk Wiki back-end (port of ox-wk.el)
---
--- DokuWiki and Creole markup (github.com/w-vi/ox-wk.el). Derived from the
--- HTML back-end, like ox-wk: what it has no markup for (the table of
--- contents, footnotes, sub- and superscripts, special blocks, ...) is
--- written as HTML.

local ox = require("org.export.ox")
local element = require("org.export.element")
local html = require("org.export.html")
local utils = require("org.utils")
local prefix_lines = require("org.export.markdown").prefix_lines

local M = {}

M.extension = "txt"

local fmt = string.format
local nw = ox.nw
local trim = ox.trim

local function creole(info)
  return info.wk_style == "creole"
end

--- (ox-wk--creole-nowiki) Creole has little markup: the rest is preformatted.
local function nowiki(contents, newline)
  return "{{{" .. (newline and "\n" or "") .. contents .. "}}}"
end

local T = {}

T.bold = function(_, contents)
  return fmt("**%s**", contents or "")
end

T.underline = function(_, contents)
  return fmt("__%s__", contents or "")
end

T.italic = function(_, contents)
  return fmt("//%s//", contents or "")
end

T["fixed-width"] = function(el, _, info)
  if creole(info) then
    return nowiki(el.value)
  end
  return fmt("''%s''", el.value)
end

T.code = function(el, _, info)
  if creole(info) then
    return nowiki(el.value)
  end
  return "<code" .. (el.language and fmt(" %s> ", el.language) or "> ") .. el.value .. "</code>"
end
T["inline-src-block"] = T.code

T.verbatim = function(el, _, info)
  if creole(info) then
    return nowiki(el.value)
  elseif info.wk_org_verbatim == "monospace" then
    return T["fixed-width"](el, nil, info)
  end
  return fmt("%%%% %s %%%%", el.value)
end

T["src-block"] = function(el, _, info)
  local content = ox.format_code_default(el, info)
  if creole(info) then
    return nowiki(content, true)
  end
  return "<code" .. (el.language and fmt(" %s>\n", el.language) or ">\n") .. content .. "</code>"
end
T["example-block"] = T["src-block"]

local function ignore()
  return nil
end
T["footnote-definition"] = ignore
T["footnote-reference"] = ignore

T.headline = function(el, contents, info)
  if el.footnote_section_p then
    return nil
  end
  local level = ox.get_relative_level(el, info)
  local title = ox.data(el.title, info)
  local todo = info.with_todo_keywords and el.todo_keyword and (ox.data(el.todo_keyword, info) .. " ") or ""
  local tags = ""
  if info.with_tags then
    local tl = ox.get_tags(el, info)
    if #tl > 0 then
      tags = "     :" .. table.concat(tl, ":") .. ":"
    end
  end
  local priority = (info.with_priority and el.priority) and fmt("[#%s] ", el.priority) or ""
  local heading = todo .. priority .. title
  local low = ox.low_level_p(el, info)
  if (low and low > 3) or level > (creole(info) and 6 or 5) then
    -- no headline markup this deep: a list item
    local bullet = ox.numbered_headline_p(el, info) and "-" or "*"
    return "  " .. bullet .. heading .. tags .. "\n\n" .. (contents and prefix_lines(contents, "    ") or "")
  elseif creole(info) then
    return string.rep("=", level) .. " " .. heading .. tags .. "\n\n" .. (contents or "")
  end
  local markup = string.rep("=", 7 - level)
  return markup .. " " .. heading .. tags .. " " .. markup .. "\n\n" .. (contents or "")
end

T["horizontal-rule"] = function()
  return "----"
end

T.item = function(el, contents, info)
  local ordered = el.parent.list_type == "ordered"
  local level, p = 0, el.parent
  while p and (p.type == "plain-list" or p.type == "item") do
    if p.type == "plain-list" then
      level = level + 1
    end
    p = p.parent
  end
  local bullet
  if creole(info) then
    bullet = string.rep(ordered and "#" or "*", level)
  else
    bullet = string.rep(" ", 2 * level) .. (ordered and "-" or "*")
  end
  -- ox-wk means to write the checkbox but never does (org-differences)
  local box = ({ on = "[X] ", trans = "[-] ", off = "[ ] " })[el.checkbox or ""] or ""
  local tag = el.tag and fmt("**%s:** ", ox.data(el.tag, info)) or ""
  return bullet .. " " .. box .. tag .. (contents and trim(contents) or "")
end

T["line-break"] = function()
  return "  \\\\ "
end

--- An absolute file name expanded like expand-file-name, nil for a relative one.
local function absolute(raw)
  if utils.is_absolute(raw) or raw:match("^~") then
    -- forward slashes, like expand-file-name (":p" keeps \ on Windows)
    return vim.fs.normalize(vim.fn.fnamemodify(utils.expand_vars(raw), ":p"))
  end
end

local function dotted(number)
  if type(number) ~= "table" then
    return tostring(number)
  end
  local parts = {}
  for i, x in ipairs(number) do
    parts[i] = tostring(x)
  end
  return table.concat(parts, ".")
end

T.link = function(el, desc, info)
  local ltype = el.link_type
  local raw = el.path
  desc = nw(desc)
  if ltype == "custom-id" or ltype == "id" then
    local dest = ox.resolve_id_link(el, info)
    if dest.type == "plain-text" then
      -- another file
      local path = html.link_org_as_html(dest.value, info)
      return desc and fmt("[[%s|%s]]", path, desc) or fmt("<%s>", path)
    end
    local section = fmt(ox.translate("See section %s", "html", info), dotted(ox.get_headline_number(dest, info) or {}))
    return (desc and (desc .. " ") or "") .. "#" .. section
  end
  if ox.inline_image_p(el, info.html_inline_image_rules, true) then
    local path = absolute(raw) or raw
    local caption = ox.data(ox.get_caption(element.parent_element(el)) or {}, info)
    return fmt("{{%s|%s}}", path, nw(caption) or path)
  end
  if ltype == "coderef" then
    local r = ox.resolve_coderef(raw, info)
    return (ox.get_coderef_format(raw, desc):gsub("%%s", function()
      return tostring(r)
    end))
  end
  if ltype == "radio" then
    local dest = ox.resolve_radio_link(el, info)
    return dest and ox.data(dest.contents, info) or desc
  end
  if ltype == "fuzzy" then
    local dest = ox.resolve_fuzzy_link(el, info)
    if desc then
      return desc
    end
    local number = ox.get_ordinal(dest, info)
    return number and dotted(number) or nil
  end
  local path = raw
  if ltype == "http" or ltype == "https" or ltype == "ftp" then
    path = ltype .. ":" .. raw
  elseif ltype == "file" then
    raw = html.link_org_as_html(raw, info)
    local abs = absolute(raw)
    path = abs and ("file://" .. abs) or raw
  end
  return desc and fmt("[[%s|%s]]", path, desc) or path
end

T.paragraph = function(el, contents)
  local first = el.contents[1]
  if contents and first and first.type == "plain-text" and first.value:sub(1, 1) == "#" then
    return "\\" .. contents
  end
  return contents
end

local function contents_only(_, contents)
  return contents
end
T["plain-list"] = contents_only
T.section = contents_only
T.table = contents_only

T["plain-text"] = function(text, info, node)
  if info.with_smart_quotes and node then
    text = ox.activate_smart_quotes(text, "html", info, node)
  end
  -- in ox-wk's order: the \ put before # and ![ is itself protected
  text = text:gsub("\n#", "\n\\#")
  text = text:gsub("!%[", "\\![")
  text = text:gsub("([`%*_\\])", "\\%1")
  if info.with_special_strings then
    text = html.convert_special_strings(text)
  end
  if info.preserve_breaks then
    text = text:gsub("[ \t]*\n", "  \n")
  end
  return text
end

T["quote-block"] = function(_, contents)
  return prefix_lines((contents or ""):gsub("\n$", ""), "> ")
end

T.template = function(contents)
  return contents
end

T["table-row"] = function(el, contents, info)
  contents = nw(contents) or ""
  if creole(info) then
    return contents ~= "" and ("|" .. contents) or ""
  end
  return contents .. (ox.table_row_ends_header_p(el, info) and "^" or "")
end

T["table-cell"] = function(el, contents, info)
  -- an empty cell is "nil" in ox-wk's Creole (org-differences)
  contents = contents or ""
  if ox.table_row_starts_header_p(el.parent, info) then
    return creole(info) and fmt("=%s|", contents) or ("^ " .. contents)
  elseif ox.table_cell_starts_colgroup_p(el, info) then
    return creole(info) and (contents .. "|") or ("|" .. contents .. "|")
  end
  return contents .. "|"
end

M.transcoders = T

M.backend = ox.define_backend("wk", {
  parent = "html",
  transcoders = T,
  options = function()
    local c = (require("org.config").opts.export or {}).wk or {}
    return {
      { "wk_style", nil, nil, c.style or "doku" },
      { "wk_org_verbatim", nil, nil, c.org_verbatim or "monospace" },
    }
  end,
})

return M
