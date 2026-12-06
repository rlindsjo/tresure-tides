class_name FogSystem
extends RefCounted
## Reveals tiles within a ship's vision for its captain. Vision is a regular
## octagon with flat sides facing up, down, left and right (see in_vision).

## Apothem of the vision octagon: distance from the ship to each flat side, in tiles.
const VISION_RADIUS: float = 5.5

## Largest |dx| + |dy| inside the octagon: the cut corners sit at apothem * sqrt(2).
const VISION_DIAGONAL: float = VISION_RADIUS * 1.4142135623730951


static func run(state: VoyageState, _events: Array[GameEvent]) -> void:
	for ship: Ship in state.ships:
		var captain: Captain = state.get_captain(ship.captain_id)
		if captain != null:
			reveal(captain, state.map, ship.position)


## True if a point at `offset` (point minus ship position, tile units) is inside the
## vision octagon, boundary included. The single vision measure: the fog reveal and
## Visibility.can_see both use it, so they cannot disagree.
static func in_vision(offset: Vector2) -> bool:
	var dx: float = absf(offset.x)
	var dy: float = absf(offset.y)
	return dx <= VISION_RADIUS and dy <= VISION_RADIUS and dx + dy <= VISION_DIAGONAL


## Marks every tile whose centre is in vision of `centre` as revealed.
static func reveal(captain: Captain, map: SeaMap, centre: Vector2) -> void:
	# The octagon fits in a square of half-side VISION_RADIUS; +1 covers the tile
	# containing the ship being off-centre.
	var r: int = int(ceil(VISION_RADIUS)) + 1
	var cx: int = int(floor(centre.x))
	var cy: int = int(floor(centre.y))
	for y: int in range(maxi(0, cy - r), mini(map.height, cy + r + 1)):
		for x: int in range(maxi(0, cx - r), mini(map.width, cx + r + 1)):
			if in_vision(Vector2(x + 0.5, y + 0.5) - centre):
				captain.fog[y * map.width + x] = 1
