extends GutTest
## Freckles: deterministic marks on land only, near the cell they belong to.


func _map(kind: int) -> SeaMap:
	var m: SeaMap = SeaMap.create(12, 12)
	for y in 12:
		for x in 12:
			m.set_kind(Vector2i(x, y), kind)
	return m


func test_sea_has_no_freckles() -> void:
	assert_eq(Freckles.plan(_map(TileKind.Kind.SEA)).size(), 0)


func test_same_map_gives_the_same_freckles() -> void:
	assert_eq(Freckles.plan(_map(TileKind.Kind.SAND)), Freckles.plan(_map(TileKind.Kind.SAND)))


func test_freckles_take_the_kind_of_their_ground() -> void:
	var sand: Array[Dictionary] = Freckles.plan(_map(TileKind.Kind.SAND))
	var grass: Array[Dictionary] = Freckles.plan(_map(TileKind.Kind.GRASS))
	assert_gt(sand.size(), 0)
	assert_gt(grass.size(), 0)
	for f: Dictionary in sand:
		assert_false(f["grass"])
	for f: Dictionary in grass:
		assert_true(f["grass"])


func test_freckles_stay_near_their_land_cell() -> void:
	var m: SeaMap = _map(TileKind.Kind.SEA)
	m.set_kind(Vector2i(5, 5), TileKind.Kind.SAND)
	m.set_kind(Vector2i(7, 3), TileKind.Kind.SAND)
	m.set_kind(Vector2i(2, 9), TileKind.Kind.SAND)
	var px: float = float(ViewConstants.TILE_PX)
	for f: Dictionary in Freckles.plan(m):
		var nearest: float = INF
		for c: Vector2 in [Vector2(5.5, 5.5), Vector2(7.5, 3.5), Vector2(2.5, 9.5)]:
			nearest = minf(nearest, (f["pos"] as Vector2).distance_to(c * px))
		assert_lt(nearest, Freckles.SPREAD_PX + 0.01)
