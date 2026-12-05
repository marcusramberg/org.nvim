-- Wiki back-end (a port of ox-wk). The .txt files next to the fixtures were
-- written by Emacs 31.1 with Org 9.8.7 and ox-wk d34d1b7
-- (github.com/w-vi/ox-wk.el): tests/fixtures/export/wk/gen.el.

local ox = require("org.export.ox")
local root = vim.fs.normalize(vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h"))
local dir = root .. "/fixtures/export/wk"

local function read(path)
  local f = assert(io.open(path, "rb"))
  local s = f:read("*a")
  f:close()
  return s
end

-- the files end with a newline; the ids Org makes up for elements without one differ from run to run
local function ids(s)
  return (s:gsub("org%x%x%x%x%x%x%x", "orgID"))
end

local function wk(lines, opts)
  return (ox.export_as("wk", lines, opts or {}))
end

local function has(s, sub)
  ok(s:find(sub, 1, true), "missing: " .. sub .. "\n---\n" .. s)
end

-- export options merged over the defaults (with_config replaces `export`)
local function with_export(overrides)
  local saved
  before_each(function()
    local opts = require("org.config").opts
    saved = opts.export
    opts.export = vim.tbl_deep_extend("force", vim.deepcopy(saved), overrides)
  end)
  after_each(function()
    require("org.config").opts.export = saved
  end)
end

local function golden(name, expected)
  local src = dir .. "/" .. name .. ".org"
  eq(ids(read(dir .. "/" .. expected .. ".txt")), ids(wk(vim.fn.readfile(src), { filename = src })) .. "\n")
end

describe("export wk: Emacs ox-wk output, dokuwiki", function()
  it("markup, blocks, lists, links, tables and deep headlines", function()
    golden("elements", "elements")
  end)

  it("low level headlines, the HTML table of contents and footnotes", function()
    golden("low", "low")
  end)

  it("inline source, absolute files and the verbatim markup", function()
    local out = wk({ "src_wiki[:exports code]{return 1} and [[file:/tmp/abs.txt][absolute]]" }, { body_only = true })
    has(out, "<code wiki> return 1</code>")
    ok(out:match("%[%[file://.*/tmp/abs%.txt|absolute%]%]"), out)
    require("org.config").opts.export.wk.org_verbatim = "verbatim"
    local verb = wk({ "=a b=" }, { body_only = true })
    require("org.config").opts.export.wk.org_verbatim = "monospace"
    eq("%% a b %%\n", verb)
  end)

  it("writes checkboxes and empty cells (ox-wk drops the first)", function()
    eq(
      "  * [X] done\n  * [ ] open\n  * [-] part\n",
      wk({ "- [X] done", "- [ ] open", "- [-] part" }, { body_only = true })
    )
    eq("^ ^ lead^\n||v|\n", wk({ "|   | lead |", "|---+------|", "|   | v    |" }, { body_only = true }))
  end)
end)

describe("export wk: Emacs ox-wk output, creole", function()
  with_export({ wk = { style = "creole" } })

  it("markup, blocks, lists, links, tables and deep headlines", function()
    golden("elements", "elements-creole")
  end)

  it("low level headlines", function()
    golden("low", "low-creole")
  end)

  it("an empty cell is empty (ox-wk writes nil)", function()
    eq("|=|=lead|\n||v|\n", wk({ "|   | lead |", "|---+------|", "|   | v    |" }, { body_only = true }))
  end)
end)

describe("export wk: the dispatcher", function()
  it("writes FILE.txt", function()
    local d = vim.fn.tempname()
    vim.fn.mkdir(d, "p")
    d = require("org.utils").realpath(d)
    vim.fn.writefile({ "#+OPTIONS: toc:nil", "* Head", "text" }, d .. "/page.org")
    vim.cmd.edit(d .. "/page.org")
    local out = require("org.export").export("wk")
    eq(d .. "/page.txt", out)
    eq({ "====== Head ======", "", "text" }, vim.fn.readfile(out))
    vim.cmd("bwipeout!")
  end)
end)
