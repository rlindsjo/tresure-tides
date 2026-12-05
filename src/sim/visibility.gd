class_name Visibility
extends RefCounted
## What a captain can see: live sight around its own ship, and the fog it has
## already revealed. Read-only helpers for presentation and order picking.


## True if `position` (tile units) is within FogSystem.REVEAL_RADIUS of the
## viewer's ship, boundary included (same measure as the fog). The fog measures
## to tile centres, so callers checking a cell pass Vector2(cell) + Vector2(0.5, 0.5).
## False for an unknown viewer.
static func can_see(state: VoyageState, viewer_id: int, position: Vector2) -> bool:
	var ship: Ship = state.get_ship(viewer_id)
	if ship == null:
		return false
	return ship.position.distance_squared_to(position) \
			<= FogSystem.REVEAL_RADIUS * FogSystem.REVEAL_RADIUS


## Ships the viewer can currently see (its own included), sorted by captain id.
static func visible_ships(state: VoyageState, viewer_id: int) -> Array[Ship]:
	var out: Array[Ship] = []
	if state.get_ship(viewer_id) == null:
		return out
	for ship: Ship in state.ships:
		if ship.captain_id == viewer_id or can_see(state, viewer_id, ship.position):
			out.append(ship)
	out.sort_custom(func(a: Ship, b: Ship) -> bool: return a.captain_id < b.captain_id)
	return out


## True if the cell is in the captain's fog as revealed. False for an unknown
## captain or a cell off the map.
static func is_revealed(state: VoyageState, viewer_id: int, cell: Vector2i) -> bool:
	var captain: Captain = state.get_captain(viewer_id)
	if captain == null or not state.map.in_bounds(cell):
		return false
	return captain.fog[cell.y * state.map.width + cell.x] == 1
