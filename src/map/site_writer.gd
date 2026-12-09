class_name SiteWriter
extends RefCounted
## Turns chosen sites into WreckSite, TreasureSite and harbour island data on a
## SeaMap, drawing wreck contents from the generator's random source.

const CARGO_MIN: int = 2
const CARGO_MAX: int = 4
const GOLD_MIN: int = 1
const GOLD_MAX: int = 3
const GOODS: Array[String] = ["wood", "fish"]


## `wreck_tiles[i]` is a beach tile and `wreck_landings[i]` the stop cell it is
## worked from; the wreck's `boat_tiles` is the BoatPath distance between them.
## Wreck ids follow that order; `piece_count` randomly chosen wrecks carry a map
## piece. `treasure` holds sites with tile, access, beach, walk_tiles and
## boat_tiles set; their ids follow the array. Islands listed in
## `harbour_islands` (indices into map.islands) become harbours with the
## matching entry of `harbour_docks` and `harbour_piers` (arrays of cells).
static func write(map: SeaMap, rng: SeededRandom, wreck_tiles: Array[Vector2i],
		wreck_landings: Array[Vector2i], piece_count: int, treasure: Array[TreasureSite],
		harbour_islands: Array[int], harbour_docks: Array[Vector2i],
		harbour_piers: Array = []) -> void:
	var with_piece: Array[int] = []
	for i: int in wreck_tiles.size():
		with_piece.append(i)
	rng.shuffle(with_piece)
	with_piece.resize(piece_count)
	for i: int in wreck_tiles.size():
		var wreck := WreckSite.new()
		wreck.id = i
		wreck.tile = wreck_tiles[i]
		wreck.landing = wreck_landings[i]
		wreck.boat_tiles = BoatPath.tiles(map, wreck.landing, wreck.tile)
		wreck.gold = rng.randi_range(GOLD_MIN, GOLD_MAX)
		for _c: int in rng.randi_range(CARGO_MIN, CARGO_MAX):
			wreck.cargo.append(GOODS[rng.randi_range(0, GOODS.size() - 1)])
		wreck.map_piece = with_piece.has(i)
		map.wrecks.append(wreck)
	for i: int in treasure.size():
		treasure[i].id = i
		map.treasure_spots.append(treasure[i])
	for k: int in harbour_islands.size():
		var isl: IslandSite = map.islands[harbour_islands[k]]
		isl.harbour = true
		isl.dock = harbour_docks[k]
		isl.pier.clear()
		if k < harbour_piers.size():
			for c: Vector2i in harbour_piers[k]:
				isl.pier.append(c)
