extends GutTest

const W: int = 48
const H: int = 30


func _open_mask() -> PackedByteArray:
	var b: PackedByteArray = PackedByteArray()
	b.resize(W * H)
	return b


func test_places_between_10_and_16_islands_with_sequential_ids() -> void:
	var m: SeaMap = SeaMap.create(W, H)
	assert_true(IslandPlacer.place(m, SeededRandom.new(1), _open_mask()))
	assert_between(m.islands.size(), MapRules.ISLANDS_MIN, MapRules.ISLANDS_MAX)
	for i: int in m.islands.size():
		assert_eq(m.islands[i].id, i)
		assert_false(m.islands[i].harbour)


func test_blocked_cells_never_become_land() -> void:
	var blocked: PackedByteArray = _open_mask()
	for y: int in H:
		for x: int in range(0, 10):
			blocked[y * W + x] = 1
	var m: SeaMap = SeaMap.create(W, H)
	assert_true(IslandPlacer.place(m, SeededRandom.new(4), blocked))
	for isl: IslandSite in m.islands:
		for t: Vector2i in isl.tiles:
			assert_gte(t.x, 10)


func test_fails_when_there_is_no_room() -> void:
	var blocked: PackedByteArray = _open_mask()
	blocked.fill(1)
	var m: SeaMap = SeaMap.create(W, H)
	assert_false(IslandPlacer.place(m, SeededRandom.new(1), blocked))


func test_block_around_marks_a_chebyshev_ring() -> void:
	var blocked: PackedByteArray = _open_mask()
	var cells: Array[Vector2i] = [Vector2i(5, 5)]
	IslandPlacer.block_around(blocked, W, H, cells, 1)
	assert_eq(blocked[4 * W + 4], 1)
	assert_eq(blocked[6 * W + 6], 1)
	assert_eq(blocked[7 * W + 5], 0)
	IslandPlacer.block_around(blocked, W, H, [Vector2i(0, 0)] as Array[Vector2i], 1)  # edge: no overflow
	assert_eq(blocked[1 * W + 1], 1)
