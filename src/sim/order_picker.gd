class_name OrderPicker
extends RefCounted
## Turns a tap on a map cell into the command it most plausibly means.
## Reachability is not checked here: the sim rejects unreachable targets.

## A home islet counts as the captain's when its nearest dock is within this
## Chebyshev distance.
const HOME_ISLET_RANGE: int = 4
## How far (Chebyshev) to look for sea beside a tapped piece of land.
const NEAREST_SEA_RANGE: int = 3


## The command for tapping `cell`, or null for no order. Except for treasure
## spots the captain already knows, never reveals what is on an unseen cell.
static func pick(state: VoyageState, captain_id: int, cell: Vector2i) -> Command:
	var captain: Captain = state.get_captain(captain_id)
	var map: SeaMap = state.map
	if captain == null or not map.in_bounds(cell):
		return null
	# A known spot counts even under fog: the captain already knows it is there.
	var access: Variant = _known_treasure_access(state, captain, cell)
	if access != null:
		return _sail(state, captain_id, access)
	if map.is_sailable(cell):
		return _sail(state, captain_id, cell)
	if not Visibility.is_revealed(state, captain_id, cell):
		return _sail_near(state, captain_id, cell)
	var island: IslandSite = _island_at(map, cell)
	if island != null and island.harbour:
		var claim: IslandClaim = state.get_claim(island.id)
		if claim != null and claim.owner == captain_id:
			return _sail(state, captain_id, island.dock)
		var c := ClaimCommand.new()
		_tag(c, state, captain_id)
		c.island_id = island.id
		return c
	if island == null and _is_own_home_islet(map, captain, cell):
		return _sail(state, captain_id, captain.home_dock)
	return _sail_near(state, captain_id, cell)


static func _tag(cmd: Command, state: VoyageState, captain_id: int) -> void:
	cmd.captain_id = captain_id
	cmd.tick = state.tick


static func _sail(state: VoyageState, captain_id: int, target: Vector2i) -> SailToCommand:
	var c := SailToCommand.new()
	_tag(c, state, captain_id)
	c.target = target
	return c


## SailTo the nearest sailable cell to `cell`, or null if none is close enough.
static func _sail_near(state: VoyageState, captain_id: int, cell: Vector2i) -> Command:
	var map: SeaMap = state.map
	var best: Vector2i = cell
	var best_d: int = -1
	# Scan order is y then x, so with a strict "<" the first found among equal
	# distances is the one with the lower y, then the lower x.
	for dy: int in range(-NEAREST_SEA_RANGE, NEAREST_SEA_RANGE + 1):
		for dx: int in range(-NEAREST_SEA_RANGE, NEAREST_SEA_RANGE + 1):
			var p := Vector2i(cell.x + dx, cell.y + dy)
			if not map.is_sailable(p):
				continue
			var d: int = dx * dx + dy * dy
			if best_d < 0 or d < best_d:
				best_d = d
				best = p
	if best_d < 0:
		return null
	return _sail(state, captain_id, best)


static func _island_at(map: SeaMap, cell: Vector2i) -> IslandSite:
	for island: IslandSite in map.islands:
		if island.tiles.has(cell):
			return island
	return null


## The access cell of a known, undug treasure spot buried on `cell`, else null.
static func _known_treasure_access(state: VoyageState, captain: Captain, cell: Vector2i) -> Variant:
	for spot: TreasureSpot in state.treasure:
		if spot.tile == cell and not spot.dug and captain.known_treasure.has(spot.id):
			return spot.access
	return null


## True if the nearest home dock (Chebyshev, lowest slot on ties) is within
## HOME_ISLET_RANGE of `cell` and is the captain's.
static func _is_own_home_islet(map: SeaMap, captain: Captain, cell: Vector2i) -> bool:
	var best: Vector2i = Vector2i.ZERO
	var best_d: int = -1
	for dock: Vector2i in map.home_docks:
		var d: int = maxi(absi(dock.x - cell.x), absi(dock.y - cell.y))
		if best_d < 0 or d < best_d:
			best_d = d
			best = dock
	return best_d >= 0 and best_d <= HOME_ISLET_RANGE and best == captain.home_dock
