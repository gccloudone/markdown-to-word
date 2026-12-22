-- evidence.lua
--
-- Inlines the contents of linked local evidence files into the rendered
-- document. In Markdown, evidence is referenced as links to files on disk
-- (e.g. `[clusterroles/solution-builder](evidence/AC-3/....yaml)`). Those
-- relative links are useless in a DOCX/PDF, so this filter replaces a bullet
-- list of such links with, for each entry: a bold caption (the link label and
-- the file path) followed by a fenced code block containing the file's
-- contents. Links to remote URLs or missing files are left untouched.

-- Map file extensions to a code-block language for syntax context.
local LANG_BY_EXT = {
  yaml = "yaml", yml = "yaml", json = "json", tf = "hcl",
  hcl = "hcl", sh = "bash", bash = "bash", toml = "toml",
  ini = "ini", txt = "text", conf = "text", cfg = "text",
  xml = "xml", py = "python", js = "javascript", ts = "typescript",
}

-- Directory of the primary input file, used to resolve relative link targets.
local function input_dir()
  local files = PANDOC_STATE.input_files
  if files and #files > 0 and files[1] then
    return files[1]:match("^(.*)[/\\]") or "."
  end
  return "."
end

local BASE_DIR = input_dir()

local function has_scheme(target)
  -- http:, https:, mailto:, ftp:, etc.
  return target:match("^%a[%w+.-]*:") ~= nil
end

local function strip_fragment(target)
  return (target:gsub("#.*$", ""))
end

local function resolve(target)
  if target:match("^[/\\]") then
    return target
  end
  return BASE_DIR .. "/" .. target
end

local function read_file(path)
  local fh = io.open(path, "r")
  if not fh then return nil end
  local content = fh:read("*a")
  fh:close()
  return content
end

local function ext_of(path)
  local e = path:match("%.([%w]+)$")
  return e and e:lower() or nil
end

-- Extract the first Link inline from a list of inlines, if any.
local function first_link(inlines)
  for _, il in ipairs(inlines) do
    if il.t == "Link" then return il end
  end
  return nil
end

-- Given a BulletList item (a list of blocks), return the Link if the item is
-- essentially a single link to a local file that exists on disk.
local function item_evidence_link(item)
  if #item ~= 1 then return nil end
  local blk = item[1]
  if blk.t ~= "Plain" and blk.t ~= "Para" then return nil end
  local link = first_link(blk.content)
  if not link then return nil end
  local target = strip_fragment(link.target)
  if target == "" or has_scheme(target) then return nil end
  local path = resolve(target)
  local content = read_file(path)
  if not content then return nil end
  return { link = link, target = target, path = path, content = content }
end

function BulletList(el)
  -- Only transform lists whose every item is a local evidence-file link.
  local hits = {}
  for _, item in ipairs(el.content) do
    local hit = item_evidence_link(item)
    if not hit then return nil end -- mixed/other content: leave list untouched
    table.insert(hits, hit)
  end
  if #hits == 0 then return nil end

  local blocks = {}
  for _, hit in ipairs(hits) do
    local label = pandoc.utils.stringify(hit.link.content)
    if label == "" then label = hit.target end
    -- Caption: bold label plus the source path for traceability.
    table.insert(blocks, pandoc.Para({
      pandoc.Strong({ pandoc.Str(label) }),
      pandoc.Space(),
      pandoc.Str("(" .. hit.target .. ")"),
    }))
    -- Trim a single trailing newline for tidy code blocks.
    local body = hit.content:gsub("\n$", "")
    local lang = ext_of(hit.target)
    local attr = lang and pandoc.Attr("", { LANG_BY_EXT[lang] or lang }) or pandoc.Attr()
    table.insert(blocks, pandoc.CodeBlock(body, attr))
  end
  return blocks
end
