extends GutTest

const W: int = 30
const H: int = 20


func _all_allowed() -> PackedByteArray:
	var a: PackedByteArray = PackedByteArray()
	a.resize(W * H)
	a.fill(1)
	return a


func _connected(cells: Array[Vector2i]) -> bool:
	var seen: Dictionary = {cells[0]: true}
	var queue: Array[Vector2i] = [cells[0]]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if cells.has(c + d) and not seen.has(c + d):
				seen[c + d] = true
				queue.append(c + d)
	return seen.size() == cells.size()


func test_grow_reaches_target_size_and_stays_connected() -> void:
	var rng := SeededRandom.new(1)
	for target: int in [3, 10, 25]:
		var cells: Array[Vector2i] = IslandShaper.grow(rng, W, H, Vector2i(15, 10), target, _all_allowed())
		assert_gte(cells.size(), target, "target %d" % target)
		assert_true(_connected(cells))


func test_grow_is_deterministic() -> void:
	var a: Array[Vector2i] = IslandShaper.grow(SeededRandom.new(5), W, H, Vector2i(15, 10), 20, _all_allowed())
	var b: Array[Vector2i] = IslandShaper.grow(SeededRandom.new(5), W, H, Vector2i(15, 10), 20, _all_allowed())
	assert_eq(a, b)


func test_grow_stays_inside_allowed_cells() -> void:
	var allowed: PackedByteArray = PackedByteArray()
	allowed.resize(W * H)
	for y: int in range(8, 12):
		for x: int in range(10, 14):
			allowed[y * W + x] = 1
	var cells: Array[Vector2i] = IslandShaper.grow(SeededRandom.new(2), W, H, Vector2i(11, 9), 50, allowed)
	assert_eq(cells.size(), 16, "fills the whole 4x4 pocket and nothing else")
	for c: Vector2i in cells:
		assert_eq(allowed[c.y * W + c.x], 1)


func test_grow_from_a_disallowed_start_gives_nothing() -> void:
	var allowed: PackedByteArray = _all_allowed()
	allowed[10 * W + 15] = 0
	assert_true(IslandShaper.grow(SeededRandom.new(1), W, H, Vector2i(15, 10), 5, allowed).is_empty())
	assert_true(IslandShaper.grow(SeededRandom.new(1), W, H, Vector2i(-1, 3), 5, _all_allowed()).is_empty())


func test_grow_leaves_no_enclosed_sea_holes() -> void:
	for s: int in 40:
		var cells: Array[Vector2i] = IslandShaper.grow(SeededRandom.new(s), W, H, Vector2i(15, 10), 30, _all_allowed())
		var lo := Vector2i(100, 100)
		var hi := Vector2i(-1, -1)
		for c: Vector2i in cells:
			lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
			hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
		var sea: Array[Vector2i] = []
		for y: int in range(lo.y - 1, hi.y + 2):
			for x: int in range(lo.x - 1, hi.x + 2):
				if not cells.has(Vector2i(x, y)):
					sea.append(Vector2i(x, y))
		assert_true(_connected(sea), "seed %d: sea around the island is one piece" % s)


func test_random_size_covers_small_medium_and_large() -> void:
	var rng := SeededRandom.new(3)
	var small: bool = false
	var large: bool = false
	for _i: int in 300:
		var n: int = IslandShaper.random_size(rng)
		assert_between(n, IslandShaper.SIZE_SMALL_MIN, IslandShaper.SIZE_LARGE_MAX)
		small = small or n <= IslandShaper.SIZE_SMALL_MAX
		large = large or n > IslandShaper.SIZE_MEDIUM_MAX
	assert_true(small and large)


func test_paint_makes_edge_cells_sand_and_inner_cells_grass_or_rock() -> void:
	var m: SeaMap = SeaMap.create(W, H)
	var cells: Array[Vector2i] = []
	for y: int in range(5, 10):
		for x: int in range(5, 10):
			cells.append(Vector2i(x, y))
	IslandShaper.paint(m, SeededRandom.new(1), cells)
	for c: Vector2i in cells:
		var inner: bool = c.x > 5 and c.x < 9 and c.y > 5 and c.y < 9
		var kind: int = m.get_kind(c)
		if inner:
			assert_true(kind == TileKind.Kind.GRASS or kind == TileKind.Kind.ROCK, str(c))
		else:
			assert_eq(kind, TileKind.Kind.SAND, str(c))
	assert_eq(m.get_kind(Vector2i(4, 4)), TileKind.Kind.SEA)


func test_a_diagonal_corner_gap_makes_a_cell_sand() -> void:
	var m: SeaMap = SeaMap.create(W, H)
	var cells: Array[Vector2i] = []
	for y: int in range(5, 8):
		for x: int in range(5, 8):
			if Vector2i(x, y) != Vector2i(7, 7):
				cells.append(Vector2i(x, y))
	IslandShaper.paint(m, SeededRandom.new(1), cells)
	assert_eq(m.get_kind(Vector2i(6, 6)), TileKind.Kind.SAND, "centre touches the missing corner")


func test_paint_with_zero_rock_chance_paints_no_rock() -> void:
	var m: SeaMap = SeaMap.create(20, 20)
	var cells: Array[Vector2i] = []
	for y: int in range(2, 17):
		for x: int in range(2, 17):
			cells.append(Vector2i(x, y))
	IslandShaper.paint(m, SeededRandom.new(5), cells, 0.0)
	for c: Vector2i in cells:
		assert_ne(m.get_kind(c), TileKind.Kind.ROCK)
	assert_eq(m.get_kind(Vector2i(8, 8)), TileKind.Kind.GRASS)
