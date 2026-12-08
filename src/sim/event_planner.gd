class_name EventPlanner
extends RefCounted
## Plans the voyage's one event from the seed (spec M4 T4). Own generator, never
## state.rng. Draw order: kind, start tick, seed, then kind-specific params.

const KINDS: Array[String] = [VoyageEvent.KIND_FOG_BANK, VoyageEvent.KIND_TREASURE_REVEAL]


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
	return e


## Sailable cells at least EVENT_DOCK_CLEAR_TILES from every home dock, row-major.
static func _far_sea_cells(map: SeaMap) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in map.height:
		for x: int in map.width:
			var cell := Vector2i(x, y)
			if not Passability.is_open(map, cell):
				continue
			var centre := Vector2(x + 0.5, y + 0.5)
			var ok: bool = true
			for dock: Vector2i in map.home_docks:
				if centre.distance_to(Vector2(dock) + Vector2(0.5, 0.5)) \
						< SimConstants.EVENT_DOCK_CLEAR_TILES:
					ok = false
					break
			if ok:
				out.append(cell)
	return out
