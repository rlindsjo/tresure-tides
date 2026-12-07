class_name OrderPicker
extends RefCounted
## Turns a tap on a map cell into the command it most plausibly means.
## Reachability is not checked here: the sim rejects unreachable targets.

## How far (Chebyshev) to look for sea beside a tapped piece of land.
const NEAREST_SEA_RANGE: int = 3
## A tap on the captain's home dock or within this Chebyshev distance of it
## (land or sea) sails home. Elsewhere on the home island is ordinary land.
const HOME_PORT_TAP_SLOP: int = 1


## The command ordering ship `ship_id` for tapping `cell`, or null for no order
## (also null if the ship is not the captain's). Except for treasure
## spots the captain already knows, never reveals what is on an unseen cell.
static func pick(state: VoyageState, captain_id: int, ship_id: int, cell: Vector2i) -> Command:
	var captain: Captain = state.get_captain(captain_id)
	var map: SeaMap = state.map
	var ship: Ship = state.get_ship(ship_id)
	if captain == null or ship == null or ship.captain_id != captain_id \
			or not map.in_bounds(cell):
		return null
	# A known spot counts even under fog: the captain already knows it is there.
	var access: Variant = _known_treasure_access(state, captain, cell)
	if access != null:
		return _sail(state, ship_id, access)
	# Wrecks and beach crates are only targets on cells the captain has seen.
	if Visibility.is_revealed(state, captain_id, cell):
		var landing: Variant = _loot_landing(state, cell)
		if landing != null:
			return _sail(state, ship_id, landing)
	if _is_at_own_port(captain, cell):
		return _sail(state, ship_id, captain.home_dock)
	if Passability.is_open(map, cell):
		return _sail(state, ship_id, cell)
	if not Visibility.is_revealed(state, captain_id, cell):
		return _sail_near(state, ship_id, cell)
	var island: IslandSite = _island_at(map, cell)
	if island != null and island.harbour:
		var claim: IslandClaim = state.get_claim(island.id)
		if claim != null and claim.owner == captain_id:
			return _sail(state, ship_id, island.dock)
		var c := ClaimCommand.new()
		_tag(c, state, ship_id)
		c.island_id = island.id
		return c
	return _sail_near(state, ship_id, cell)


static func _tag(cmd: ShipCommand, state: VoyageState, ship_id: int) -> void:
	cmd.captain_id = state.get_ship(ship_id).captain_id
	cmd.ship_id = ship_id
	cmd.tick = state.tick


static func _sail(state: VoyageState, ship_id: int, target: Vector2i) -> SailToCommand:
	var c := SailToCommand.new()
	_tag(c, state, ship_id)
	c.target = target
	return c


## SailTo the nearest sailable cell to `cell`, or null if none is close enough.
static func _sail_near(state: VoyageState, ship_id: int, cell: Vector2i) -> Command:
	var map: SeaMap = state.map
	var best: Vector2i = cell
	var best_d: int = -1
	# Scan order is y then x, so with a strict "<" the first found among equal
	# distances is the one with the lower y, then the lower x.
	for dy: int in range(-NEAREST_SEA_RANGE, NEAREST_SEA_RANGE + 1):
		for dx: int in range(-NEAREST_SEA_RANGE, NEAREST_SEA_RANGE + 1):
			var p := Vector2i(cell.x + dx, cell.y + dy)
			if not Passability.is_open(map, p):
				continue
			var d: int = dx * dx + dy * dy
			if best_d < 0 or d < best_d:
				best_d = d
				best = p
	if best_d < 0:
		return null
	return _sail(state, ship_id, best)


static func _island_at(map: SeaMap, cell: Vector2i) -> IslandSite:
	for island: IslandSite in map.islands:
		if island.tiles.has(cell):
			return island
	return null


## The landing cell of a wreck with loot left, else of a present beach crate,
## on `cell`; null if neither. Does not check fog: the caller does.
static func _loot_landing(state: VoyageState, cell: Vector2i) -> Variant:
	for wreck: Wreck in state.wrecks:
		if wreck.tile == cell and not wreck.is_empty():
			return wreck.landing
	for crate: Crate in state.crates:
		if crate.is_beach() and crate.is_present() and crate.tile == cell:
			return crate.landing
	return null


## The access cell of a known, undug treasure spot whose tile or beach is
## `cell`, else null.
static func _known_treasure_access(state: VoyageState, captain: Captain, cell: Vector2i) -> Variant:
	for spot: TreasureSpot in state.treasure:
		if (spot.tile == cell or spot.beach == cell) and not spot.dug and captain.known_treasure.has(spot.id):
			return spot.access
	return null


## True if `cell` is the captain's home dock or within HOME_PORT_TAP_SLOP of it.
static func _is_at_own_port(captain: Captain, cell: Vector2i) -> bool:
	var d: Vector2i = cell - captain.home_dock
	return maxi(absi(d.x), absi(d.y)) <= HOME_PORT_TAP_SLOP
