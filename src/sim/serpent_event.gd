class_name SerpentEvent
extends RefCounted
## Sea serpent (spec M4 T5). Its state lives in event.params: start (cell), pos (Vector2,
## floats), waypoint (cell) and cooldown_until (tick), all written at planning, so
## there is nothing to do in begin or finish. Runs from EventSystem on every tick of the
## event from start_tick to end_tick - 1, after collect and dropped-crate grabs: a ship
## that sits on a crate takes it first, and a grabbed dropped crate is never swallowed.
## Each tick: pick a waypoint (every SERPENT_WAYPOINT_TICKS since start_tick, or once
## inside the waypoint's cell), move toward it, then swallow one crate if off cooldown.
## The serpent stays on water and at least EVENT_DOCK_CLEAR_TILES from every home dock:
## a step that would break either is not taken and the waypoint is dropped (set to the
## serpent's own cell, so the next tick picks a new one).

const EVENT_CRATE_SWALLOWED: String = "crate_swallowed"
const KIND_FISH: String = "fish"
const KIND_DROPPED: String = "dropped"
const STEP_TILES: float = SimConstants.SERPENT_SPEED_TILES_PER_S / float(SimConstants.TICKS_PER_SECOND)


static func tick(state: VoyageState, e: VoyageEvent, events: Array[GameEvent]) -> void:
	var pos: Vector2 = e.params["pos"]
	var waypoint: Vector2i = e.params["waypoint"]
	if (state.tick - e.start_tick) % SimConstants.SERPENT_WAYPOINT_TICKS == 0 \
			or Vector2i(pos.floor()) == waypoint:
		waypoint = _pick_waypoint(state, e, pos, waypoint)
	var target: Vector2 = Vector2(waypoint) + Vector2(0.5, 0.5)
	var to_target: Vector2 = target - pos
	var dist: float = to_target.length()
	if dist > 0.0:
		var next: Vector2 = target if dist <= STEP_TILES else pos + to_target / dist * STEP_TILES
		if _can_enter(state, next):
			pos = next
		else:
			waypoint = Vector2i(pos.floor())
	e.params["pos"] = pos
	e.params["waypoint"] = waypoint
	if state.tick >= int(e.params["cooldown_until"]) and _swallow(state, pos, events):
		e.params["cooldown_until"] = state.tick + SimConstants.SERPENT_COOLDOWN_TICKS


static func _can_enter(state: VoyageState, position: Vector2) -> bool:
	return Passability.is_open(state.map, Vector2i(position.floor())) \
		and EventPlanner.is_clear_of_docks(state.map, position)


## Uniform over the sailable cells within SERPENT_WAYPOINT_TILES (centre distance) that
## keep clear of the docks, scanned row-major; `old` if there is none.
static func _pick_waypoint(state: VoyageState, e: VoyageEvent, pos: Vector2, old: Vector2i) -> Vector2i:
	var reach: int = ceili(SimConstants.SERPENT_WAYPOINT_TILES)
	var here := Vector2i(pos.floor())
	var cells: Array[Vector2i] = []
	for y: int in range(here.y - reach, here.y + reach + 1):
		for x: int in range(here.x - reach, here.x + reach + 1):
			var cell := Vector2i(x, y)
			var centre := Vector2(x + 0.5, y + 0.5)
			if Passability.is_open(state.map, cell) \
					and centre.distance_to(pos) <= SimConstants.SERPENT_WAYPOINT_TILES \
					and EventPlanner.is_clear_of_docks(state.map, centre):
				cells.append(cell)
	if cells.is_empty():
		return old
	var rng := SeededRandom.new(e.seed ^ state.tick)
	return cells[rng.randi_range(0, cells.size() - 1)]


## Swallows the nearest present fish crate within the radius (ties: lowest id), else the
## nearest dropped crate (ties: lowest id). True if something was swallowed.
static func _swallow(state: VoyageState, pos: Vector2, events: Array[GameEvent]) -> bool:
	var radius_sq: float = SimConstants.SERPENT_SWALLOW_RADIUS_TILES \
		* SimConstants.SERPENT_SWALLOW_RADIUS_TILES
	var fish: Crate = null
	var best: float = radius_sq
	for crate: Crate in state.crates:
		if crate.is_beach() or not crate.is_present():
			continue
		var d: float = (Vector2(crate.tile) + Vector2(0.5, 0.5)).distance_squared_to(pos)
		if d <= best and (fish == null or d < best):
			fish = crate
			best = d
	if fish != null:
		fish.respawn_at = state.tick + CrateSystem.RESPAWN_TICKS
		var at: Vector2 = Vector2(fish.tile) + Vector2(0.5, 0.5)
		_emit(state, events, KIND_FISH, fish.id, fish.kind, at)
		return true
	var drop: DroppedCrate = null
	best = radius_sq
	for crate: DroppedCrate in state.dropped:
		var d: float = crate.position.distance_squared_to(pos)
		if d <= best and (drop == null or d < best):
			drop = crate
			best = d
	if drop == null:
		return false
	state.dropped.erase(drop)
	_emit(state, events, KIND_DROPPED, drop.id, drop.kind, drop.position)
	return true


static func _emit(state: VoyageState, events: Array[GameEvent], kind: String, crate_id: int,
		item: String, at: Vector2) -> void:
	events.append(GameEvent.make(EVENT_CRATE_SWALLOWED, state.tick,
		{"kind": kind, "crate_id": crate_id, "item": item, "position": [at.x, at.y]}))
