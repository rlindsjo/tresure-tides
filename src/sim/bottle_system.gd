class_name BottleSystem
extends RefCounted
## Message-in-a-bottle pickups (spec M4 T3). Uses only `state.bottle_rng`, never
## `state.rng`, so every other random stream is untouched.
##
## collect (before salvage): a ship on a bottle's cell takes it and the captain gets
## a treasure reveal. spawn (after the ranking update): expire, then if due place a
## new bottle, near a trailing captain when there is one.
##
## Draw order on a due tick: (1) jitter for the next due tick; (2) if a spawn is
## allowed and more than one captain trails, one draw picks which; (3) one draw over
## the candidate cells (none if the list is empty).

const EVENT_BOTTLE_SPAWNED: String = "bottle_spawned"
const EVENT_BOTTLE_COLLECTED: String = "bottle_collected"
const EVENT_BOTTLE_EXPIRED: String = "bottle_expired"


## One draw in [-BOTTLE_JITTER_TICKS, +BOTTLE_JITTER_TICKS] from the bottle stream.
static func jitter(state: VoyageState) -> int:
	return state.bottle_rng.randi_range(-SimConstants.BOTTLE_JITTER_TICKS,
		SimConstants.BOTTLE_JITTER_TICKS)


static func collect(state: VoyageState, events: Array[GameEvent]) -> void:
	if state.bottles.is_empty():
		return
	for ship: Ship in state.ships:  # sorted by id
		var captain: Captain = state.get_captain(ship.captain_id)
		if captain == null:
			continue
		var cell: Vector2i = ship.cell()
		for bottle: Bottle in state.bottles:  # sorted by id
			if bottle.tile != cell:
				continue
			# One bottle per ship per tick. With nothing left to reveal the bottle
			# stays where it is until it expires.
			if TreasureReveal.reveal_nearest(state, captain, cell, events) < 0:
				continue
			events.append(GameEvent.make(EVENT_BOTTLE_COLLECTED, state.tick,
				{"captain_id": captain.id, "ship_id": ship.id, "bottle_id": bottle.id}))
			state.bottles.erase(bottle)
			break


static func spawn(state: VoyageState, events: Array[GameEvent]) -> void:
	var alive: Array[Bottle] = []
	for bottle: Bottle in state.bottles:
		if state.tick >= bottle.expires_tick:
			events.append(GameEvent.make(EVENT_BOTTLE_EXPIRED, state.tick,
				{"bottle_id": bottle.id}))
		else:
			alive.append(bottle)
	state.bottles = alive
	if state.tick < state.next_bottle_tick:
		return
	var interval: int = SimConstants.BOTTLE_CATCHUP_INTERVAL_TICKS if not state.trailing.is_empty() \
		else SimConstants.BOTTLE_INTERVAL_TICKS
	state.next_bottle_tick = state.tick + interval + jitter(state)
	if state.bottles.size() >= SimConstants.BOTTLE_MAX_ALIVE:
		return
	var target: int = -1
	var cells: Array[Vector2i] = []
	if not state.trailing.is_empty():
		target = state.trailing[0]
		if state.trailing.size() > 1:
			target = state.trailing[state.bottle_rng.randi_range(0, state.trailing.size() - 1)]
		cells = _catchup_cells(state, target)
	if cells.is_empty():
		target = -1
		cells = _uniform_cells(state)
	if cells.is_empty():
		return
	var bottle := Bottle.new()
	bottle.id = state.next_bottle_id
	state.next_bottle_id += 1
	bottle.tile = cells[state.bottle_rng.randi_range(0, cells.size() - 1)]
	bottle.expires_tick = state.tick + SimConstants.BOTTLE_LIFETIME_TICKS
	bottle.for_captain_id = target
	state.bottles.append(bottle)
	events.append(GameEvent.make(EVENT_BOTTLE_SPAWNED, state.tick,
		{"bottle_id": bottle.id, "tile": [bottle.tile.x, bottle.tile.y],
			"for_captain_id": target}))


static func _is_free(state: VoyageState, cell: Vector2i) -> bool:
	if not Passability.is_open(state.map, cell):
		return false
	for b: Bottle in state.bottles:
		if b.tile == cell:
			return false
	return true


## Sailable cells at least BOTTLE_DOCK_CLEAR_TILES from every home dock, row-major.
static func _uniform_cells(state: VoyageState) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var clear: float = SimConstants.BOTTLE_DOCK_CLEAR_TILES
	for y: int in state.map.height:
		for x: int in state.map.width:
			var cell := Vector2i(x, y)
			if not _is_free(state, cell):
				continue
			var centre := Vector2(x + 0.5, y + 0.5)
			var ok: bool = true
			for c: Captain in state.captains:
				if centre.distance_to(Vector2(c.home_dock) + Vector2(0.5, 0.5)) < clear:
					ok = false
					break
			if ok:
				out.append(cell)
	return out


## Cells for a bottle meant for `captain_id`: free, 3 to 8 tiles (inclusive) from the
## captain's nearest ship, reachable by sea from that ship, already seen by the captain
## and outside the vision of every ship of a captain who is not trailing. Row-major.
static func _catchup_cells(state: VoyageState, captain_id: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var captain: Captain = state.get_captain(captain_id)
	var mine: Array[Ship] = state.ships_of(captain_id)
	if captain == null or mine.is_empty():
		return out
	var watchers: Array[Ship] = []
	for ship: Ship in state.ships:
		if not state.trailing.has(ship.captain_id):
			watchers.append(ship)
	var fields: Dictionary = {}  # ship id -> DistanceField, built when first needed
	var map: SeaMap = state.map
	var max_t: float = SimConstants.CATCHUP_MAX_TILES
	for y: int in map.height:
		for x: int in map.width:
			var centre := Vector2(x + 0.5, y + 0.5)
			var nearest: Ship = null
			var best: float = INF
			for ship: Ship in mine:  # id order: ties keep the lowest id
				# Cell centre to cell centre, as the spec says (not the exact position).
				var d: float = centre.distance_to(Vector2(ship.cell()) + Vector2(0.5, 0.5))
				if d < best:
					best = d
					nearest = ship
			if best < SimConstants.CATCHUP_MIN_TILES or best > max_t:
				continue
			var cell := Vector2i(x, y)
			if captain.fog[y * map.width + x] == 0 or not _is_free(state, cell):
				continue
			var watched: bool = false
			for ship: Ship in watchers:
				if FogSystem.in_vision(centre - ship.position):
					watched = true
					break
			if watched:
				continue
			if not fields.has(nearest.id):
				fields[nearest.id] = DistanceField.from(map, nearest.cell())
			if (fields[nearest.id] as DistanceField).is_reachable(cell):
				out.append(cell)
	return out
