class_name Ports
extends RefCounted
## Ports (spec M3 T4): every home dock and every claimed harbour island. Port
## safety lives in state.port_safety (key -> 0..100).

const HOME_PREFIX: String = "home:"
const ISLAND_PREFIX: String = "island:"


## One current port.
class Port extends RefCounted:
	var key: String = ""
	var cell: Vector2i = Vector2i.ZERO
	var owner_id: int = -1
	var level: int = 1
	var is_home: bool = false


	## The dock cell centre, where distances are measured to.
	func centre() -> Vector2:
		return Vector2(cell) + Vector2(0.5, 0.5)


static func home_key(captain_id: int) -> String:
	return HOME_PREFIX + str(captain_id)


static func island_key(island_id: int) -> String:
	return ISLAND_PREFIX + str(island_id)


## Dock level of a captain's ports (1..3): from the player's trade fee bonus
## (100/125/150 percent are dock levels 1/2/3), 1 for every other captain.
static func dock_level(state: VoyageState, captain_id: int) -> int:
	return 1 + (VoyageBonuses.value(state, captain_id, VoyageBonuses.TRADE_FEE_PERCENT) - 100) / 25


## Every current port, sorted by key (string compare).
static func all(state: VoyageState) -> Array[Port]:
	var out: Array[Port] = []
	for captain: Captain in state.captains:
		var p := Port.new()
		p.key = home_key(captain.id)
		p.cell = captain.home_dock
		p.owner_id = captain.id
		p.level = dock_level(state, captain.id)
		p.is_home = true
		out.append(p)
	for claim: IslandClaim in state.claims:
		if claim.owner == -1:
			continue
		var island: IslandSite = state.map.get_island(claim.island_id)
		if island == null:
			continue
		var p := Port.new()
		p.key = island_key(claim.island_id)
		p.cell = island.dock
		p.owner_id = claim.owner
		p.level = dock_level(state, claim.owner)
		out.append(p)
	out.sort_custom(func(a: Port, b: Port) -> bool: return a.key < b.key)
	return out


## The current ports owned by a captain, sorted by key.
static func of_captain(state: VoyageState, captain_id: int) -> Array[Port]:
	var out: Array[Port] = []
	for p: Port in all(state):
		if p.owner_id == captain_id:
			out.append(p)
	return out


## The current port with this key, or null.
static func find(state: VoyageState, key: String) -> Port:
	for p: Port in all(state):
		if p.key == key:
			return p
	return null


## Creates the safety entry (PORT_SAFETY_START) of every port that has none.
static func ensure_safety(state: VoyageState) -> void:
	for p: Port in all(state):
		if not state.port_safety.has(p.key):
			state.port_safety[p.key] = SimConstants.PORT_SAFETY_START


static func safety(state: VoyageState, key: String) -> int:
	return int(state.port_safety.get(key, SimConstants.PORT_SAFETY_START))


## True if `key` names a port that can exist in this state: a home dock of a
## captain or a harbour island of the map (it need not be claimed now).
static func is_possible_key(state: VoyageState, key: String) -> bool:
	if key.begins_with(HOME_PREFIX):
		var rest: String = key.substr(HOME_PREFIX.length())
		return rest.is_valid_int() and str(int(rest)) == rest \
			and state.get_captain(int(rest)) != null
	if key.begins_with(ISLAND_PREFIX):
		var rest: String = key.substr(ISLAND_PREFIX.length())
		if not rest.is_valid_int() or str(int(rest)) != rest:
			return false
		var island: IslandSite = state.map.get_island(int(rest))
		return island != null and island.harbour
	return false


## Port choice (spec): among ports with safety >= REFUSE_BELOW that `nav` can
## reach from `from_cell`, the highest offer * safety/100 / (1 + distance/20);
## ties go to the lower key. Returns {"port": Port, "path": Array[Vector2i]},
## or an empty dictionary if none is eligible.
static func choose(state: VoyageState, nav: NavGrid, position: Vector2) -> Dictionary:
	var from_cell := Vector2i(floori(position.x), floori(position.y))
	var best_port: Port = null
	var best_score: float = -1.0
	var best_path: Array[Vector2i] = []
	for p: Port in all(state):
		var s: int = safety(state, p.key)
		if s < SimConstants.PORT_SAFETY_REFUSE_BELOW:
			continue
		var offer: float = 1.0 + 0.25 * float(p.level - 1)
		var score: float = offer * (float(s) / 100.0) \
			/ (1.0 + position.distance_to(p.centre()) / 20.0)
		# Ports come sorted by key, so a strict ">" keeps the lower key on ties.
		if score > best_score:
			var path: Array[Vector2i] = nav.find_path(from_cell, p.cell)
			if path.is_empty():
				continue
			best_port = p
			best_path = path
			best_score = score
	if best_port == null:
		return {}
	return {"port": best_port, "path": best_path}
