class_name EventPlanner
extends RefCounted
## Plans the voyage's one event from the seed (spec M4 T4). Own generator, never
## state.rng. Draw order: kind, start tick, seed, then kind-specific params.

## The weighted table after "none": every kind has EVENT_KIND_WEIGHT (spec M4 T5).
const KINDS: Array[String] = [VoyageEvent.KIND_FOG_BANK, VoyageEvent.KIND_TREASURE_REVEAL,
	VoyageEvent.KIND_TAILWIND, VoyageEvent.KIND_SERPENT]
## The 8 compass directions as (dx, dy); diagonals are normalised when used.
const _DIRECTIONS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1),
	Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]


## The planned event, or null for none (also when the kind's params cannot be placed).
static func plan(map: SeaMap, seed_value: int, duration_ticks: int) -> VoyageEvent:
	var rng := SeededRandom.new(seed_value ^ SimConstants.EVENT_SALT)
	var total: int = SimConstants.EVENT_NONE_WEIGHT + KINDS.size() * SimConstants.EVENT_KIND_WEIGHT
	var v: int = rng.randi_range(0, total - 1)
	if v < SimConstants.EVENT_NONE_WEIGHT:
		return null
	var e := VoyageEvent.new()
	e.kind = KINDS[(v - SimConstants.EVENT_NONE_WEIGHT) / SimConstants.EVENT_KIND_WEIGHT]
	e.start_tick = rng.randi_range(floori(SimConstants.EVENT_MIN_FRACTION * duration_ticks),
		floori(SimConstants.EVENT_MAX_FRACTION * duration_ticks))
	e.seed = rng.randi_range(0, 2147483646)
	e.end_tick = e.start_tick + VoyageEvent.length_of(e.kind)
	if e.kind == VoyageEvent.KIND_FOG_BANK:
		var cells: Array[Vector2i] = _far_sea_cells(map)
		if cells.is_empty():
			return null
		e.params = {"cell": cells[rng.randi_range(0, cells.size() - 1)],
			"radius": SimConstants.FOG_BANK_RADIUS_TILES}
	elif e.kind == VoyageEvent.KIND_SERPENT:
		var cells: Array[Vector2i] = _far_sea_cells(map)
		if cells.is_empty():
			return null
		var start: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
		e.params = {"start": start, "pos": Vector2(start) + Vector2(0.5, 0.5),
			"waypoint": start, "cooldown_until": 0}
	elif e.kind == VoyageEvent.KIND_TAILWIND:
		var lanes: Array = _plan_lanes(map, rng)
		if lanes.is_empty():
			return null
		e.params = {"lanes": lanes}
	return e


## Up to LANE_COUNT lanes. Per lane, up to LANE_MAX_TRIES tries of two draws each: a
## `from` cell (uniform over the row-major sailable list), then a direction index.
## `to` = from + unit(dir) * LANE_LENGTH_TILES, each coordinate rounded with roundi
## (half away from zero) and clamped into the map; a try whose (to - from) is shorter
## than 1 tile is redrawn. A lane with no good try is dropped.
static func _plan_lanes(map: SeaMap, rng: SeededRandom) -> Array:
	var sea: Array[Vector2i] = []
	for y: int in map.height:
		for x: int in map.width:
			if Passability.is_open(map, Vector2i(x, y)):
				sea.append(Vector2i(x, y))
	var lanes: Array = []
	if sea.is_empty():
		return lanes
	for i: int in SimConstants.LANE_COUNT:
		for attempt: int in SimConstants.LANE_MAX_TRIES:
			var from: Vector2i = sea[rng.randi_range(0, sea.size() - 1)]
			var dir: Vector2 = Vector2(_DIRECTIONS[rng.randi_range(0, 7)]).normalized()
			var raw: Vector2 = Vector2(from) + dir * SimConstants.LANE_LENGTH_TILES
			var to := Vector2i(clampi(roundi(raw.x), 0, map.width - 1),
				clampi(roundi(raw.y), 0, map.height - 1))
			if Vector2(to - from).length() >= 1.0:
				lanes.append({"from": from, "to": to})
				break
	return lanes


## Sailable cells at least EVENT_DOCK_CLEAR_TILES from every home dock, row-major.
static func _far_sea_cells(map: SeaMap) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in map.height:
		for x: int in map.width:
			var cell := Vector2i(x, y)
			if not Passability.is_open(map, cell):
				continue
			if is_clear_of_docks(map, Vector2(x + 0.5, y + 0.5)):
				out.append(cell)
	return out


## True if `position` (tiles) is at least EVENT_DOCK_CLEAR_TILES from every home dock centre.
static func is_clear_of_docks(map: SeaMap, position: Vector2) -> bool:
	for dock: Vector2i in map.home_docks:
		if position.distance_to(Vector2(dock) + Vector2(0.5, 0.5)) \
				< SimConstants.EVENT_DOCK_CLEAR_TILES:
			return false
	return true
