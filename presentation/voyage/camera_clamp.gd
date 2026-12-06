class_name CameraClamp
extends RefCounted
## Pure camera maths in world pixels: clamping to the map and zoom fitting.

## Free space around the map the camera may show, in tiles.
const MARGIN_TILES: int = 2
const ZOOM_MIN: float = 0.5
const ZOOM_MAX: float = 2.0


## World rectangle (pixels) the camera view may cover: the map plus the margin.
static func bounds(map_tiles: Vector2i) -> Rect2:
	var m: float = float(MARGIN_TILES * ViewConstants.TILE_PX)
	var size := Vector2(map_tiles) * float(ViewConstants.TILE_PX)
	return Rect2(Vector2(-m, -m), size + Vector2(m, m) * 2.0)


## Nearest camera centre to `center` whose view stays inside the bounds. On an
## axis where the view is larger than the bounds, the bounds' centre.
static func clamp_center(center: Vector2, map_tiles: Vector2i, view_px: Vector2,
		zoom: float) -> Vector2:
	var area: Rect2 = bounds(map_tiles)
	var half: Vector2 = view_px / zoom * 0.5
	var out: Vector2 = center
	for axis: int in 2:
		var lo: float = area.position[axis] + half[axis]
		var hi: float = area.end[axis] - half[axis]
		out[axis] = (area.position[axis] + area.end[axis]) * 0.5 if lo > hi \
				else clampf(center[axis], lo, hi)
	return out


## Zoom at which the whole map (no margin) fits the view. May be below ZOOM_MIN.
static func fit_zoom(map_tiles: Vector2i, view_px: Vector2) -> float:
	var world := Vector2(map_tiles) * float(ViewConstants.TILE_PX)
	return minf(view_px.x / world.x, view_px.y / world.y)


## Overview zoom when `inset` (x = top px, y = bottom px) of the view are kept free
## for HUD panels.
static func overview_zoom(map_tiles: Vector2i, view_px: Vector2, inset: Vector2) -> float:
	return fit_zoom(map_tiles, view_px - Vector2(0.0, inset.x + inset.y))


## Camera centre (world px) that puts the map's middle in the free part of the view.
static func overview_center(map_tiles: Vector2i, zoom: float, inset: Vector2) -> Vector2:
	var middle: Vector2 = Vector2(map_tiles) * float(ViewConstants.TILE_PX) * 0.5
	return middle - Vector2(0.0, (inset.x - inset.y) * 0.5) / zoom


static func clamp_zoom(zoom: float) -> float:
	return clampf(zoom, ZOOM_MIN, ZOOM_MAX)


## World point under a screen position for a camera centred on `center`.
static func screen_to_world(screen: Vector2, center: Vector2, view_px: Vector2,
		zoom: float) -> Vector2:
	return center + (screen - view_px * 0.5) / zoom


## Camera centre after zooming from `zoom` to `new_zoom` so that the world point
## under `screen` stays under it.
static func center_after_zoom(screen: Vector2, center: Vector2, view_px: Vector2,
		zoom: float, new_zoom: float) -> Vector2:
	var anchor: Vector2 = screen_to_world(screen, center, view_px, zoom)
	return anchor - (screen - view_px * 0.5) / new_zoom
