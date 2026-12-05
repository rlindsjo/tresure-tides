class_name HomePlacer
extends RefCounted
## Places each captain's home dock in its corner, with a small home islet
## beside it, and marks the surrounding "home waters" as no-island ground.
## Home islets are scenery: they are land but not entries in `map.islands`.

## Home waters: no other island and no loot within this many tiles of a dock.
const HOME_RADIUS: int = 4
## Islands keep this far from a dock, so the docks of harbour islands (one
## tile off an island) still lie outside the home waters.
const ISLAND_KEEPOUT: int = HOME_RADIUS + 1
## Dock distance from the map edge, per axis.
const EDGE_OFFSET_MIN: int = 4
const EDGE_OFFSET_MAX: int = 6
const ISLET_SIZE_MIN: int = 3
const ISLET_SIZE_MAX: int = 5
## Land may not come closer than this to the map edge.
const EDGE_MARGIN: int = 2


## Fills map.home_docks (slots 0 TL, 1 TR, 2 BR, 3 BL; the first
## captain_count of them), paints the islets and returns the `blocked` mask for
## island placement. Returns an empty mask if an islet could not be grown.
static func place(map: SeaMap, rng: SeededRandom) -> PackedByteArray:
	var w: int = map.width
	var h: int = map.height
	var blocked: PackedByteArray = PackedByteArray()
	blocked.resize(w * h)
	for y: int in h:
		for x: int in w:
			if x < EDGE_MARGIN or y < EDGE_MARGIN or x >= w - EDGE_MARGIN or y >= h - EDGE_MARGIN:
				blocked[y * w + x] = 1
	for slot: int in map.captain_count:
		var dock: Vector2i = _dock_for_slot(slot, w, h, rng)
		map.home_docks.append(dock)
		for y: int in range(dock.y - ISLAND_KEEPOUT, dock.y + ISLAND_KEEPOUT + 1):
			for x: int in range(dock.x - ISLAND_KEEPOUT, dock.x + ISLAND_KEEPOUT + 1):
				var near: bool = Vector2i(x - dock.x, y - dock.y).length_squared() <= ISLAND_KEEPOUT * ISLAND_KEEPOUT
				if near and x >= 0 and y >= 0 and x < w and y < h:
					blocked[y * w + x] = 1
	for slot: int in map.captain_count:
		var islet: Array[Vector2i] = _place_islet(map, rng, map.home_docks[slot], slot)
		if islet.is_empty():
			return PackedByteArray()
		IslandPlacer.block_around(blocked, w, h, islet, 1)
	return blocked


static func _dock_for_slot(slot: int, w: int, h: int, rng: SeededRandom) -> Vector2i:
	var ox: int = rng.randi_range(EDGE_OFFSET_MIN, EDGE_OFFSET_MAX)
	var oy: int = rng.randi_range(EDGE_OFFSET_MIN, EDGE_OFFSET_MAX)
	var right: bool = slot == 1 or slot == 2
	var bottom: bool = slot == 2 or slot == 3
	return Vector2i(w - 1 - ox if right else ox, h - 1 - oy if bottom else oy)


## Grows a few sand tiles in the dock's corner direction, starting on an
## orthogonal neighbour of the dock; returns the cells (empty on failure). The islet stays on the corner side of the
## dock and off the map edge margin, so the dock keeps open sea on its far side.
static func _place_islet(map: SeaMap, rng: SeededRandom, dock: Vector2i, slot: int) -> Array[Vector2i]:
	var w: int = map.width
	var h: int = map.height
	var dx: int = 1 if (slot == 1 or slot == 2) else -1
	var dy: int = 1 if (slot == 2 or slot == 3) else -1
	var allowed: PackedByteArray = PackedByteArray()
	allowed.resize(w * h)
	for y: int in h:
		for x: int in w:
			var cell := Vector2i(x, y)
			var corner_side: bool = (x - dock.x) * dx >= 0 and (y - dock.y) * dy >= 0
			var edge_ok: bool = x >= 1 and y >= 1 and x < w - 1 and y < h - 1
			allowed[y * w + x] = 1 if (corner_side and edge_ok and cell != dock) else 0
	var start: Vector2i = dock + (Vector2i(dx, 0) if rng.chance(0.5) else Vector2i(0, dy))
	var cells: Array[Vector2i] = IslandShaper.grow(rng, w, h, start, rng.randi_range(ISLET_SIZE_MIN, ISLET_SIZE_MAX), allowed)
	for c: Vector2i in cells:
		map.set_kind(c, TileKind.Kind.SAND)
	return cells
