extends GutTest
## AmbienceGeometry: foam, sea glints and gull anchors are deterministic, capped and well placed.


func _map() -> SeaMap:
	return MapGenerator.generate(14, 4)


func _sea_only() -> SeaMap:
	var map: SeaMap = SeaMap.create(8, 6)
	map.tiles.fill(TileKind.Kind.SEA)
	return map


func _cell(p: Vector2) -> Vector2i:
	return Vector2i((p / float(ViewConstants.TILE_PX)).floor())


func test_sea_points_are_on_sea_cells_and_capped() -> void:
	var map: SeaMap = _map()
	var pts: PackedVector2Array = AmbienceGeometry.sea_points(map, AmbienceMotion.MAX_SPARKLES, map.seed)
	assert_gt(pts.size(), 0)
	assert_lte(pts.size(), AmbienceMotion.MAX_SPARKLES)
	for p: Vector2 in pts:
		assert_true(map.in_bounds(_cell(p)))
		assert_eq(map.get_kind(_cell(p)), TileKind.Kind.SEA)


func test_sea_points_are_deterministic_and_follow_the_seed() -> void:
	var a: PackedVector2Array = AmbienceGeometry.sea_points(_map(), 40, 3)
	assert_eq(a, AmbienceGeometry.sea_points(_map(), 40, 3))
	assert_ne(a, AmbienceGeometry.sea_points(_map(), 40, 4))


func test_sea_points_keep_off_cells_next_to_land() -> void:
	var map: SeaMap = _sea_only()
	map.set_kind(Vector2i(3, 3), TileKind.Kind.SAND)
	for p: Vector2 in AmbienceGeometry.sea_points(map, 100, 1):
		var d: Vector2i = (_cell(p) - Vector2i(3, 3)).abs()
		assert_gt(maxi(d.x, d.y), 1)


func test_sea_points_edge_cases() -> void:
	assert_eq(AmbienceGeometry.sea_points(SeaMap.create(0, 0), 10, 1).size(), 0)
	assert_eq(AmbienceGeometry.sea_points(_map(), 0, 1).size(), 0)
	var land: SeaMap = SeaMap.create(4, 4)
	land.tiles.fill(TileKind.Kind.GRASS)
	assert_eq(AmbienceGeometry.sea_points(land, 10, 1).size(), 0)


func test_gull_anchors_are_on_land_capped_and_deterministic() -> void:
	var map: SeaMap = _map()
	var a: PackedVector2Array = AmbienceGeometry.gull_anchors(map, AmbienceMotion.MAX_GULLS, 5)
	assert_eq(a.size(), AmbienceMotion.MAX_GULLS)
	assert_eq(a, AmbienceGeometry.gull_anchors(_map(), AmbienceMotion.MAX_GULLS, 5))
	for p: Vector2 in a:
		assert_ne(map.get_kind(_cell(p)), TileKind.Kind.SEA)


func test_gulls_are_dealt_from_the_largest_island_down() -> void:
	var map: SeaMap = _sea_only()
	map.set_kind(Vector2i(1, 1), TileKind.Kind.SAND)
	for x in range(4, 7):
		map.set_kind(Vector2i(x, 4), TileKind.Kind.GRASS)
	var a: PackedVector2Array = AmbienceGeometry.gull_anchors(map, 2, 9)
	assert_eq(_cell(a[0]).y, 4)
	assert_eq(_cell(a[1]), Vector2i(1, 1))


func test_gull_anchors_edge_cases() -> void:
	assert_eq(AmbienceGeometry.gull_anchors(_sea_only(), 8, 1).size(), 0)
	assert_eq(AmbienceGeometry.gull_anchors(SeaMap.create(0, 0), 8, 1).size(), 0)
	assert_eq(AmbienceGeometry.gull_anchors(_map(), 0, 1).size(), 0)


func test_foam_has_every_slot_in_line_pairs_and_is_deterministic() -> void:
	var foam: Array[PackedVector2Array] = AmbienceGeometry.foam(_map())
	assert_eq(foam.size(), AmbienceGeometry.FOAM_OFFSETS_PX.size() * AmbienceGeometry.FOAM_GROUPS)
	assert_eq(foam, AmbienceGeometry.foam(_map()))
	for slot: PackedVector2Array in foam:
		assert_gt(slot.size(), 0)
		assert_eq(slot.size() % 2, 0)


func test_foam_lies_off_the_coast_outline() -> void:
	var map: SeaMap = _sea_only()
	map.set_kind(Vector2i(3, 3), TileKind.Kind.SAND)
	var shape: PackedVector2Array = CoastShape.shape(CoastShape.loops(map)[0])
	for slot: PackedVector2Array in AmbienceGeometry.foam(map):
		for p: Vector2 in slot:
			assert_false(Geometry2D.is_point_in_polygon(p, shape))


func test_foam_is_empty_without_land() -> void:
	for slot: PackedVector2Array in AmbienceGeometry.foam(_sea_only()):
		assert_eq(slot.size(), 0)


func test_resample_handles_empty_and_spaces_points() -> void:
	assert_eq(AmbienceGeometry.resample(PackedVector2Array(), 9.0).size(), 0)
	var square := PackedVector2Array([Vector2.ZERO, Vector2(90, 0), Vector2(90, 90), Vector2(0, 90)])
	assert_eq(AmbienceGeometry.resample(square, 9.0).size(), 40)


func test_layer_takes_a_manual_tick_without_a_runner() -> void:
	var layer: AmbienceLayer = autofree(AmbienceLayer.new())
	layer.build(_map())
	layer.set_tick(42, 0.5)
	assert_eq(layer._time, AmbienceMotion.time_from_tick(42, 0.5))


func test_layer_takes_its_time_from_a_bound_runner() -> void:
	var runner: VoyageRunner = autofree(VoyageRunner.new())
	var classes: Array[int] = [0, 0, 0, 0]
	runner.setup(Voyage.create_from_seed(14, 5, 4, 120.0, classes))
	var layer: AmbienceLayer = autofree(AmbienceLayer.new())
	layer.build(runner.voyage.get_state().map)
	layer.bind(runner)
	runner.step_once()
	layer._process(5.0)
	var t: float = layer._time
	assert_eq(t, AmbienceMotion.time_from_tick(runner.voyage.get_state().tick, runner.alpha()))
	layer._process(5.0)
	assert_eq(layer._time, t, "no tick, no movement, whatever the frame delta")
