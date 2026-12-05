class_name FogSystem
extends RefCounted
## Reveals tiles within REVEAL_RADIUS (Euclidean, tile centre to ship position)
## of each ship for its captain.

const REVEAL_RADIUS: float = 5.0


static func run(state: VoyageState, _events: Array[GameEvent]) -> void:
	for ship: Ship in state.ships:
		var captain: Captain = state.get_captain(ship.captain_id)
		if captain != null:
			reveal(captain, state.map, ship.position)


## Marks every tile whose centre is within REVEAL_RADIUS of `centre` as revealed.
static func reveal(captain: Captain, map: SeaMap, centre: Vector2) -> void:
	var r: int = int(ceil(REVEAL_RADIUS)) + 1
	var cx: int = int(floor(centre.x))
	var cy: int = int(floor(centre.y))
	for y: int in range(maxi(0, cy - r), mini(map.height, cy + r + 1)):
		for x: int in range(maxi(0, cx - r), mini(map.width, cx + r + 1)):
			var tile_centre := Vector2(x + 0.5, y + 0.5)
			if tile_centre.distance_squared_to(centre) <= REVEAL_RADIUS * REVEAL_RADIUS:
				captain.fog[y * map.width + x] = 1
