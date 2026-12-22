-- rasterize-svg.lua
--
-- DOCX/PDF output needs a raster renderer (rsvg-convert) to embed SVG images.
-- When that renderer is missing, pandoc drops the image with a warning. This
-- filter provides a macOS fallback: if rsvg-convert is unavailable but the
-- built-in `qlmanage` (Quick Look) is present, it rasterizes each linked SVG
-- to a PNG and rewrites the image to point at that PNG.
--
-- Behaviour by environment:
--   * rsvg-convert present (e.g. CI/Linux) -> filter does nothing; pandoc
--     embeds the SVG natively.
--   * rsvg-convert missing, qlmanage present (macOS) -> SVG is rasterized.
--   * neither available -> image left unchanged (pandoc warns, as before).
--
-- Rendered PNGs are cached in a temp directory and reused across runs.

local RASTER_SIZE = 2000              -- max pixel dimension for the rendered PNG
local CACHE_DIR = (os.getenv("TMPDIR") or "/tmp") .. "/aurora-svg-cache"

-- --- Small shell/OS helpers -------------------------------------------------

-- Single-quote a string for safe use in a /bin/sh command.
local function shell_quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- Return true if a command exits successfully.
local function run(cmd)
  local ok = os.execute(cmd)
  return ok == true or ok == 0
end

local function command_exists(name)
  return run("command -v " .. name .. " >/dev/null 2>&1")
end

local function file_exists(path)
  local fh = io.open(path, "r")
  if fh then fh:close() return true end
  return false
end

-- --- Environment capabilities (resolved once) -------------------------------

local HAVE_RSVG = command_exists("rsvg-convert")
local HAVE_QLMANAGE = command_exists("qlmanage")

-- Directory of the primary input file, used to resolve relative image paths.
local function input_dir()
  local files = PANDOC_STATE.input_files
  if files and #files > 0 and files[1] then
    return files[1]:match("^(.*)[/\\]") or "."
  end
  return "."
end

local BASE_DIR = input_dir()

-- --- Path helpers -----------------------------------------------------------

local function is_svg(path)
  return path:lower():match("%.svg$") ~= nil
end

local function has_scheme(path)
  return path:match("^%a[%w+.-]*:") ~= nil
end

local function resolve(path)
  if path:match("^[/\\]") then return path end
  return BASE_DIR .. "/" .. path
end

local function basename(path)
  return path:match("([^/\\]+)$") or path
end

-- --- Rasterization ----------------------------------------------------------

-- Render an SVG to a cached PNG via qlmanage. Returns the PNG path, or nil.
local function rasterize(svg_path)
  local png_path = CACHE_DIR .. "/" .. basename(svg_path) .. ".png"
  if file_exists(png_path) then
    return png_path
  end

  run("mkdir -p " .. shell_quote(CACHE_DIR))
  -- qlmanage writes "<cache>/<svg-filename>.png" (it appends .png to the name).
  local cmd = table.concat({
    "qlmanage -t",
    "-s " .. RASTER_SIZE,
    "-o " .. shell_quote(CACHE_DIR),
    shell_quote(svg_path),
    ">/dev/null 2>&1",
  }, " ")

  if run(cmd) and file_exists(png_path) then
    return png_path
  end
  return nil
end

-- --- Filter entry point -----------------------------------------------------

function Image(el)
  -- Nothing to do if the source can already be embedded by pandoc.
  if HAVE_RSVG or not HAVE_QLMANAGE then return nil end

  local src = el.src
  if src == "" or has_scheme(src) or not is_svg(src) then return nil end

  local svg_path = resolve(src)
  if not file_exists(svg_path) then return nil end

  local png_path = rasterize(svg_path)
  if png_path then
    el.src = png_path
  end
  return el
end
