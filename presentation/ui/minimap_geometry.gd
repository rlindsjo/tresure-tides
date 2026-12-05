class_name MinimapGeometry
extends RefCounted
## Pure maths for the minimap: the map is drawn in a rectangle inside a box,
## keeping its aspect. Points are in minimap pixels, tiles in tile units.


## The largest rectangle with the map's aspect that fits the box, centred in it.
static func map_rect(map_tiles: Vector2i, box: Vector2) -> Rect2:
	if map_tiles.x <= 0 or map_tiles.y <= 0 or box.x <= 0.0 or box.y <= 0.0:
		return Rect2()
	var scale: float = minf(box.x / float(map_tiles.x), box.y / float(map_tiles.y))
	var size: Vector2 = Vector2(map_tiles) * scale
	return Rect2((box - size) * 0.5, size)


static func tile_to_point(tile: Vector2, map_tiles: Vector2i, rect: Rect2) -> Vector2:
	return rect.position + tile / Vector2(map_tiles) * rect.size


static func point_to_tile(point: Vector2, map_tiles: Vector2i, rect: Rect2) -> Vector2:
	return (point - rect.position) / rect.size * Vector2(map_tiles)


## The camera's view rectangle (tile units) on the minimap, cut to the map.
static func view_rect(view_tiles: Rect2, map_tiles: Vector2i, rect: Rect2) -> Rect2:
	var a: Vector2 = tile_to_point(view_tiles.position, map_tiles, rect)
	var b: Vector2 = tile_to_point(view_tiles.end, map_tiles, rect)
	return Rect2(a, b - a).intersection(rect)
