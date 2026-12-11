class_name FogSystem
extends RefCounted
## Reveals tiles within a ship's vision for its captain. Vision is a regular
## octagon with flat sides facing up, down, left and right (see in_vision).

## Apothem of the vision octagon: distance from the ship to each flat side, in tiles.
const VISION_RADIUS: float = 5.5

## Largest |dx| + |dy| inside the octagon: the cut corners sit at apothem * sqrt(2).
const VISION_DIAGONAL: float = VISION_RADIUS * 1.4142135623730951


static func run(state: VoyageState, _events: Array[GameEvent]) -> void:
	var bank: VoyageEvent = FogBank.active(state)
	for ship: Ship in state.ships:
		var captain: Captain = state.get_captain(ship.captain_id)
		if captain == null:
			continue
		if bank == null:
			reveal(captain, state.map, ship.position,
				VoyageBonuses.vision_radius(state, captain.id))
		else:
			reveal(captain, state.map, ship.position,
				FogBank.apothem_for(state, ship.position, captain.id),
				FogBank.centre_of(bank), SimConstants.FOG_BANK_RADIUS_TILES)


## True if a point at `offset` (point minus ship position, tile units) is inside the
## vision octagon of the given apothem, boundary included. The single vision measure:
## the fog reveal and Visibility.can_see both use it, so they cannot disagree.
static func in_vision(offset: Vector2, apothem: float = VISION_RADIUS) -> bool:
	var dx: float = absf(offset.x)
	var dy: float = absf(offset.y)
	return dx <= apothem and dy <= apothem and dx + dy <= apothem * 1.4142135623730951


## Marks every tile whose centre is in vision of `centre` as revealed. With a fog bank
## (bank_radius > 0) a tile inside the bank is revealed only if it lies within
## FOG_BANK_VISION of `centre`, so a ship outside cannot reveal bank cells it cannot see.
static func reveal(captain: Captain, map: SeaMap, centre: Vector2,
		apothem: float = VISION_RADIUS, bank_centre: Vector2 = Vector2.ZERO,
		bank_radius: float = 0.0) -> void:
	# The octagon fits in a square of half-side `apothem`; +1 covers the tile
	# containing the ship being off-centre.
	var r: int = int(ceil(apothem)) + 1
	var cx: int = int(floor(centre.x))
	var cy: int = int(floor(centre.y))
	for y: int in range(maxi(0, cy - r), mini(map.height, cy + r + 1)):
		for x: int in range(maxi(0, cx - r), mini(map.width, cx + r + 1)):
			var tile_centre := Vector2(x + 0.5, y + 0.5)
			if not in_vision(tile_centre - centre, apothem):
				continue
			if bank_radius > 0.0 and tile_centre.distance_to(bank_centre) <= bank_radius \
					and not in_vision(tile_centre - centre, SimConstants.FOG_BANK_VISION):
				continue
			captain.fog[y * map.width + x] = 1
