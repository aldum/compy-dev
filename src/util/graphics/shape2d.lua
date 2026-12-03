-- shape2d.lua

-- 2D shape rendering for Compy.
-- Fill and stroke paths using flattened coordinates
-- from bezier.lua and polygon decomposition from
-- bentley_ottmann.lua.

-- Table to become compy.graphics.shape2d

local bezier = require("util.graphics.bezier")
local bo = require("util.graphics.bentley_ottmann")

local gfx = love.graphics
local flatten_path = bezier.flatten_path
local bo_decompose = bo.bo_decompose_classified

local MIN_POLY = 6
local MIN_LINE = 4

-- Flatten cache: path table -> flat coords

local flat_cache = setmetatable({ }, { __mode = "k" })

-- Get flat coords, flatten once on first call

local function get_flat(path)
  local cached = flat_cache[path]
  if cached then
    return cached, #cached
  end
  local copy, n = flatten_path(path)
  flat_cache[path] = copy
  return copy, n
end

-- Draw array of triangles

local function draw_tris(tris)
  for _, tri in ipairs(tris) do
    gfx.polygon("fill", tri)
  end
end

-- Triangle cache

local tri_cache = setmetatable({ }, { __mode = "k" })

-- Fill convex polygon: flatten + draw

local function convex_fill(path)
  local pts, n = get_flat(path)
  if MIN_POLY <= n then
    gfx.polygon("fill", pts)
  end
end

-- Copy of the outline without its closing point.
-- A closed path often ends where it starts, and
-- love.math.triangulate fails on the repeated point.

local function open_outline(pts)
  local n = #pts
  local last = n
  if pts[1] == pts[n - 1] and pts[2] == pts[n] then
    last = n - 2
  end
  local outline = { }
  for i = 1, last do
    outline[i] = pts[i]
  end
  return outline
end

-- Fill concave polygon: triangulate once + cache

local function concave_fill(path)
  local pts, n = get_flat(path)
  if MIN_POLY <= n then
    local tris = tri_cache[path]
    if not tris then
      tris = love.math.triangulate(open_outline(pts))
      tri_cache[path] = tris
    end
    draw_tris(tris)
  end
end

-- Self-intersection decomposition cache

local selfx_cache = setmetatable({ }, { __mode = "k" })

-- Fill one decomposed sub-polygon

local function fill_sub_poly(p)
  if #p.pts >= MIN_POLY then
    if p.convex then
      gfx.polygon("fill", p.pts)
    else
      local ok, t = pcall(love.math.triangulate, p.pts)
      if ok then
        draw_tris(t)
      end
    end
  end
end

-- Get cached decomposition or compute

local function get_selfx_polys(path, pts, n)
  local polys = selfx_cache[path]
  if not polys then
    polys = bo_decompose(pts, n)
    selfx_cache[path] = polys
  end
  return polys
end

-- Fill self-intersecting path: decompose + fill

local function selfx_fill(path)
  local pts, n = get_flat(path)
  if n >= MIN_POLY then
    local polys = get_selfx_polys(path, pts, n)
    for _, p in ipairs(polys) do
      fill_sub_poly(p)
    end
  end
end

-- Stroke path: flatten + draw line

local function bezier_stroke(path)
  local pts, n = get_flat(path)
  if MIN_LINE <= n then
    gfx.line(pts)
  end
end

return {
  flatten_path = flatten_path,
  convex_fill = convex_fill,
  concave_fill = concave_fill,
  selfx_fill = selfx_fill,
  bezier_stroke = bezier_stroke,
  bo_is_convex = bo.bo_is_convex,
  bo_count_selfx = bo.bo_count_selfx,
  bo_decompose_classified = bo.bo_decompose_classified
}
