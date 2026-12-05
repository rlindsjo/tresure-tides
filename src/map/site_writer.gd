class_name SiteWriter
extends RefCounted
## Turns chosen site cells into WreckSite, TreasureSite and harbour island data
## on a SeaMap, drawing wreck contents from the generator's random source.

const CARGO_MIN: int = 2
const CARGO_MAX: int = 4
const GOLD_MIN: int = 1
const GOLD_MAX: int = 3
const GOODS: Array[String] = ["wood", "fish"]


## Wreck ids follow `wrecks` order; `piece_count` randomly chosen wrecks carry a
## map piece. Treasure ids follow the treasure arrays. Islands listed in
## `harbour_islands` (indices into map.islands) become harbours with the
## matching entry of `harbour_docks`.
static func write(map: SeaMap, rng: SeededRandom, wrecks: Array[Vector2i], piece_count: int,
		treasure_tiles: Array[Vector2i], treasure_access: Array[Vector2i],
		harbour_islands: Array[int], harbour_docks: Array[Vector2i]) -> void:
	var with_piece: Array[int] = []
	for i: int in wrecks.size():
		with_piece.append(i)
	rng.shuffle(with_piece)
	with_piece.resize(piece_count)
	for i: int in wrecks.size():
		var wreck := WreckSite.new()
		wreck.id = i
		wreck.tile = wrecks[i]
		wreck.gold = rng.randi_range(GOLD_MIN, GOLD_MAX)
		for _c: int in rng.randi_range(CARGO_MIN, CARGO_MAX):
			wreck.cargo.append(GOODS[rng.randi_range(0, GOODS.size() - 1)])
		wreck.map_piece = with_piece.has(i)
		map.wrecks.append(wreck)
	for i: int in treasure_tiles.size():
		var spot := TreasureSite.new()
		spot.id = i
		spot.tile = treasure_tiles[i]
		spot.access = treasure_access[i]
		map.treasure_spots.append(spot)
	for k: int in harbour_islands.size():
		var isl: IslandSite = map.islands[harbour_islands[k]]
		isl.harbour = true
		isl.dock = harbour_docks[k]
