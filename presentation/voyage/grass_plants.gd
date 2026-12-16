class_name GrassPlants
extends RefCounted
## Pure placement of bushes and sprigs on the larger grass areas. Same map, same plants.
## Each plant: {pos: Vector2 centre in pixels, tile: int Kenney tile number, size: float in pixels}.

const BUSH_TILES: Array[int] = [70, 71, 72]
const SPRIG_TILES: Array[int] = [87, 88]
## A grass cell needs this many grass or rock cells among its 8 neighbours.
const MIN_GRASS_NEIGHBOURS: int = 1
const PLANT_PERCENT: int = 75
const BUSH_PERCENT: int = 55
const JITTER_PX: int = 14


static func plan(map: SeaMap) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for y in map.height:
		for x in map.width:
			var cell := Vector2i(x, y)
			if map.get_kind(cell) != TileKind.Kind.GRASS:
				continue
			if _grass_neighbours(map, cell) < MIN_GRASS_NEIGHBOURS:
				continue
			var h: int = absi(hash(Vector3i(x, y, 7)))
			if h % 100 >= PLANT_PERCENT:
				continue
			var bush: bool = (h / 100) % 100 < BUSH_PERCENT
			var tiles: Array[int] = BUSH_TILES if bush else SPRIG_TILES
			var span: int = JITTER_PX * 2 + 1
			var jitter := Vector2((h / 10000) % span - JITTER_PX, (h / 1000000) % span - JITTER_PX)
			out.append({
				"pos": (Vector2(cell) + Vector2(0.5, 0.5)) * float(ViewConstants.TILE_PX) + jitter,
				"tile": tiles[(h / 7) % tiles.size()],
				"size": float(44 + (h / 13) % 13),
			})
	return out


static func _grass_neighbours(map: SeaMap, cell: Vector2i) -> int:
	var n: int = 0
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var other: Vector2i = cell + Vector2i(dx, dy)
			if other == cell or not map.in_bounds(other):
				continue
			var kind: int = map.get_kind(other)
			if kind == TileKind.Kind.GRASS or kind == TileKind.Kind.ROCK:
				n += 1
	return n
