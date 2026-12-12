class_name HarbourPropPlan
extends RefCounted
## Pure placement of the harbour-island flair: which prop stands on which land
## tile. Deterministic from the island and the blocked cells, so a rebuilt
## view looks the same. Nothing lands on the flag tile, next to the dock or on
## a loot cell, and no two props share a tile.

const SHIPYARD: String = "shipyard"
const HUT: String = "hut"
const LANTERN: String = "lantern"
const BARRELS: String = "barrels"
const SIGNPOST: String = "signpost"
const BUOY: String = "buoy"
## Land props after the shipyard, in the order they are placed.
const LAND_PROPS: Array[String] = [HUT, LANTERN, BARRELS, SIGNPOST]
## Land tiles this close (Chebyshev) to the dock stay free.
const DOCK_CLEAR: int = 1
## Buoys sit this far (tiles) from the dock centre on the sea side.
const BUOY_BACK: float = 0.45
const BUOY_SIDE: float = 0.4


## Props for one harbour island: [{kind, pos}] with `pos` in tiles (cell + 0.5
## is the tile centre). `blocked` holds cells that must stay free (loot).
## `flag` is the claim flag tile, `pier_dir` the unit step from dock to land.
static func plan(island: IslandSite, flag: Vector2i, blocked: Dictionary,
		pier_dir: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var free: Array[Vector2i] = []
	for tile: Vector2i in island.tiles:
		if tile == flag or blocked.has(tile):
			continue
		if maxi(absi(tile.x - island.dock.x), absi(tile.y - island.dock.y)) <= DOCK_CLEAR:
			continue
		free.append(tile)
	free.sort_custom(_by_cell)
	var yard: Vector2i = _nearest_to_dock(free, island.dock)
	if yard.x >= 0:
		out.append({"kind": SHIPYARD, "pos": Vector2(yard) + Vector2(0.5, 0.5)})
		free.erase(yard)
	for k in LAND_PROPS.size():
		if free.is_empty():
			break
		var i: int = posmod(island.id * 31 + k * 17 + k * k * 5, free.size())
		out.append({"kind": LAND_PROPS[k], "pos": Vector2(free[i]) + Vector2(0.5, 0.5)})
		free.remove_at(i)
	var back: Vector2 = -Vector2(pier_dir)
	var across := Vector2(-back.y, back.x)
	var centre: Vector2 = Vector2(island.dock) + Vector2(0.5, 0.5)
	for side: float in [-1.0, 1.0]:
		out.append({"kind": BUOY, "pos": centre + back * BUOY_BACK + across * BUOY_SIDE * side})
	return out


## The free tile nearest the dock (ties: lower y, then x); (-1, -1) if none.
static func _nearest_to_dock(free: Array[Vector2i], dock: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d: int = 1 << 30
	for tile: Vector2i in free:
		var d: int = (tile - dock).length_squared()
		if d < best_d:
			best = tile
			best_d = d
	return best


static func _by_cell(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)
