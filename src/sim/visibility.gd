class_name Visibility
extends RefCounted
## What a captain can see: live sight around its own ships, and the fog it has
## already revealed. Read-only helpers for presentation and order picking.


## True if `position` (tile units) is inside the vision octagon
## (FogSystem.in_vision) around any of the viewer's ships, boundary included (the same
## function the fog uses). The fog measures to tile centres, so callers checking
## a cell pass Vector2(cell) + Vector2(0.5, 0.5).
## False for an unknown viewer.
static func can_see(state: VoyageState, viewer_id: int, position: Vector2) -> bool:
	for ship: Ship in state.ships_of(viewer_id):
		if ship_sees(state, ship, position):
			return true
	return false


## True if one ship sees `position`: inside its own octagon (smaller inside a fog bank),
## and a target inside an active fog bank only within FOG_BANK_VISION (M4 T4).
static func ship_sees(state: VoyageState, ship: Ship, position: Vector2) -> bool:
	var offset: Vector2 = position - ship.position
	if not FogSystem.in_vision(offset, FogBank.apothem_for(state, ship.position, ship.captain_id)):
		return false
	if FogBank.contains(state, position) \
			and not FogSystem.in_vision(offset, SimConstants.FOG_BANK_VISION):
		return false
	return true


## All of the viewer's own ships plus the rivals any of them sees, sorted by ship id.
static func visible_ships(state: VoyageState, viewer_id: int) -> Array[Ship]:
	var out: Array[Ship] = []
	if state.first_ship_of(viewer_id) == null:
		return out
	for ship: Ship in state.ships:
		if ship.captain_id == viewer_id or can_see(state, viewer_id, ship.position):
			out.append(ship)
	out.sort_custom(func(a: Ship, b: Ship) -> bool: return a.id < b.id)
	return out


## True if the cell is in the captain's fog as revealed. False for an unknown
## captain or a cell off the map.
static func is_revealed(state: VoyageState, viewer_id: int, cell: Vector2i) -> bool:
	var captain: Captain = state.get_captain(viewer_id)
	if captain == null or not state.map.in_bounds(cell):
		return false
	return captain.fog[cell.y * state.map.width + cell.x] == 1
