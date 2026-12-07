class_name DroppedCrateSystem
extends RefCounted
## Dropped crates (spec M3 T3): spawning, grabbing and expiry.
##
## run: first every crate still alive (state.tick < expires_tick) is grabbed by
## the lowest-id ship that has a free cargo slot and is within GRAB_RANGE_TILES
## (inclusive, distance only; crates in id order, so a ship's slots fill as it
## grabs). Then crates with state.tick >= expires_tick expire. Grabbing never
## touches a ship's order or action.

const EVENT_CRATE_GRABBED: String = "crate_grabbed"
const EVENT_DROPPED_CRATE_EXPIRED: String = "dropped_crate_expired"

## Where the n-th crate lands around the drop position (n = id mod 8): a ring
## just outside GRAB_RANGE_TILES, so the ship that lost the item does not
## re-take it on the same tick.
const SPAWN_OFFSETS: Array[Vector2] = [
	Vector2(1.0, 0.0), Vector2(0.75, 0.75), Vector2(0.0, 1.0), Vector2(-0.75, 0.75),
	Vector2(-1.0, 0.0), Vector2(-0.75, -0.75), Vector2(0.0, -1.0), Vector2(0.75, -0.75),
]


## Drops one crate of `kind` near `position`; the new crate is returned.
static func spawn(state: VoyageState, position: Vector2, kind: String, source: String,
		source_captain_id: int) -> DroppedCrate:
	var crate := DroppedCrate.new()
	crate.id = state.next_drop_id
	state.next_drop_id += 1
	crate.position = _landing(state, position, crate.id)
	crate.kind = kind
	crate.expires_tick = state.tick + SimConstants.DROPPED_CRATE_LIFETIME_TICKS
	crate.source = source
	crate.source_captain_id = source_captain_id
	state.dropped.append(crate)
	return crate


## The offset spot for crate `id`, or `position` itself when that spot is off the
## map or not sailable (a crate never lands on land).
static func _landing(state: VoyageState, position: Vector2, id: int) -> Vector2:
	var spot: Vector2 = position + SPAWN_OFFSETS[id % SPAWN_OFFSETS.size()]
	var cell := Vector2i(floori(spot.x), floori(spot.y))
	if state.map.in_bounds(cell) and Passability.is_open(state.map, cell):
		return spot
	return position


static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	var left: Array[DroppedCrate] = []
	for crate: DroppedCrate in state.dropped:
		if state.tick < crate.expires_tick and _grab(state, crate, events):
			continue
		if state.tick >= crate.expires_tick:
			events.append(GameEvent.make(EVENT_DROPPED_CRATE_EXPIRED, state.tick,
				{"drop_id": crate.id, "kind": crate.kind}))
			continue
		left.append(crate)
	state.dropped = left


## True if a ship took the crate.
static func _grab(state: VoyageState, crate: DroppedCrate, events: Array[GameEvent]) -> bool:
	for ship: Ship in state.ships:
		if ship.cargo.size() >= ShipClass.cargo_slots(ship.ship_class):
			continue
		if ship.position.distance_to(crate.position) > SimConstants.GRAB_RANGE_TILES:
			continue
		ship.cargo.append(crate.kind)
		events.append(GameEvent.make(EVENT_CRATE_GRABBED, state.tick,
			{"captain_id": ship.captain_id, "ship_id": ship.id, "drop_id": crate.id,
				"kind": crate.kind, "source": crate.source,
				"source_captain_id": crate.source_captain_id}))
		return true
	return false
