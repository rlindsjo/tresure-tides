extends GutTest


func _place(captains: int, seed: int) -> Array:
	var size: Vector2i = SeaMap.size_for(captains)
	var m: SeaMap = SeaMap.create(size.x, size.y)
	m.captain_count = captains
	var blocked: PackedByteArray = HomePlacer.place(m, SeededRandom.new(seed))
	return [m, blocked]


func test_one_dock_per_captain_in_slot_order() -> void:
	var m: SeaMap = _place(3, 1)[0]
	assert_eq(m.home_docks.size(), 3)
	assert_true(m.home_docks[0].x < 24 and m.home_docks[0].y < 15, "slot 0 top-left")
	assert_true(m.home_docks[1].x >= 24 and m.home_docks[1].y < 15, "slot 1 top-right")
	assert_true(m.home_docks[2].x >= 24 and m.home_docks[2].y >= 15, "slot 2 bottom-right")


func test_docks_are_six_to_eight_tiles_from_their_edges_give_or_take_the_dock_fit_shift() -> void:
	for s: int in 20:
		var m: SeaMap = _place(4, s)[0]
		for d: Vector2i in m.home_docks:
			var ex: int = mini(d.x, m.width - 1 - d.x)
			var ey: int = mini(d.y, m.height - 1 - d.y)
			assert_between(ex, HomePlacer.EDGE_OFFSET_MIN - MapRules.DOCK_MAX_SHIFT, HomePlacer.EDGE_OFFSET_MAX + MapRules.DOCK_MAX_SHIFT)
			assert_between(ey, HomePlacer.EDGE_OFFSET_MIN - MapRules.DOCK_MAX_SHIFT, HomePlacer.EDGE_OFFSET_MAX + MapRules.DOCK_MAX_SHIFT)


## Land tiles 4-connected to the dock's neighbours (those of its first pier cell if it has a pier).
func _island_of(m: SeaMap, d: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen: Dictionary = {}
	var queue: Array[Vector2i] = []
	var slot: int = m.home_docks.find(d)
	var from: Vector2i = d
	if slot >= 0 and not (m.home_piers[slot] as Array).is_empty():
		from = m.home_piers[slot][0]
	for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if m.in_bounds(from + o) and not m.is_sailable(from + o) and not seen.has(from + o):
			seen[from + o] = true
			queue.append(from + o)
	var head: int = 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		out.append(c)
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + o
			if m.in_bounds(n) and not m.is_sailable(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	return out


func test_home_island_has_twelve_to_eighteen_tiles_in_each_corner() -> void:
	for s: int in 100:
		var m: SeaMap = _place(4, s)[0]
		assert_eq(m.home_docks.size(), 4, "seed %d" % s)
		for d: Vector2i in m.home_docks:
			var size: int = _island_of(m, d).size()
			assert_between(size, HomePlacer.HOME_ISLAND_SIZE_MIN, HomePlacer.HOME_ISLAND_SIZE_MAX, "seed %d" % s)


func test_home_island_has_grass_and_no_rock() -> void:
	for s: int in 100:
		var m: SeaMap = _place(4, s)[0]
		for d: Vector2i in m.home_docks:
			var grass: int = 0
			for c: Vector2i in _island_of(m, d):
				assert_ne(m.get_kind(c), TileKind.Kind.ROCK, "seed %d" % s)
				if m.get_kind(c) == TileKind.Kind.GRASS:
					grass += 1
			assert_gte(grass, HomePlacer.MIN_GRASS, "seed %d" % s)


func test_home_island_is_on_the_corner_side_of_the_dock_give_or_take_the_dock_fit_shift() -> void:
	for s: int in 100:
		var m: SeaMap = _place(4, s)[0]
		for slot: int in 4:
			var d: Vector2i = m.home_docks[slot]
			var dx: int = 1 if (slot == 1 or slot == 2) else -1
			var dy: int = 1 if (slot == 2 or slot == 3) else -1
			for c: Vector2i in _island_of(m, d):
				assert_gte((c.x - d.x) * dx, -MapRules.DOCK_MAX_SHIFT, "seed %d slot %d (a moved dock may sit a few tiles off the corner line)" % [s, slot])
				assert_gte((c.y - d.y) * dy, -MapRules.DOCK_MAX_SHIFT, "seed %d slot %d (a moved dock may sit a few tiles off the corner line)" % [s, slot])


func test_three_captain_maps_get_home_islands_too() -> void:
	for s: int in 30:
		var m: SeaMap = _place(3, s)[0]
		assert_eq(m.home_docks.size(), 3)
		for d: Vector2i in m.home_docks:
			assert_between(_island_of(m, d).size(), HomePlacer.HOME_ISLAND_SIZE_MIN, HomePlacer.HOME_ISLAND_SIZE_MAX)


func test_no_home_island_tile_is_within_the_edge_margin() -> void:
	for s: int in 100:
		var m: SeaMap = _place(4, s)[0]
		for d: Vector2i in m.home_docks:
			for c: Vector2i in _island_of(m, d):
				var inside: bool = c.x >= HomePlacer.EDGE_MARGIN and c.y >= HomePlacer.EDGE_MARGIN
				inside = inside and c.x < m.width - HomePlacer.EDGE_MARGIN
				inside = inside and c.y < m.height - HomePlacer.EDGE_MARGIN
				assert_true(inside, "seed %d %s" % [s, c])


func test_home_island_fails_when_the_edge_margin_squeezes_the_corner() -> void:
	var m: SeaMap = SeaMap.create(20, 20)
	var dock := Vector2i(3, 3)
	assert_true(m.in_bounds(dock))
	# Corner side of slot 0 within the margin is x, y in 2..3: 4 cells, not 12.
	assert_true(HomePlacer._place_home_island(m, SeededRandom.new(1), dock, 0).is_empty())
	for y: int in m.height:
		for x: int in m.width:
			assert_true(m.is_sailable(Vector2i(x, y)), "nothing painted on failure")


func test_inner_count_counts_cells_with_all_eight_neighbours_on_the_island() -> void:
	var block: Array[Vector2i] = []
	for y: int in 3:
		for x: int in 3:
			block.append(Vector2i(x, y))
	assert_eq(HomePlacer.inner_count(block), 1, "3x3 has one inner cell")
	var ring: Array[Vector2i] = block.duplicate()
	ring.erase(Vector2i(2, 2))
	assert_eq(HomePlacer.inner_count(ring), 0, "a missing corner makes the centre not inner")
	var wide: Array[Vector2i] = []
	for y: int in 3:
		for x: int in 4:
			wide.append(Vector2i(x, y))
	assert_eq(HomePlacer.inner_count(wide), 2)


func test_blocked_mask_covers_edge_margin_home_waters_and_islands() -> void:
	var r: Array = _place(4, 2)
	var m: SeaMap = r[0]
	var blocked: PackedByteArray = r[1]
	assert_eq(blocked[0], 1)
	assert_eq(blocked[(m.height - 1) * m.width + m.width - 1], 1)
	for d: Vector2i in m.home_docks:
		assert_eq(blocked[d.y * m.width + d.x], 1)
		var below: int = d.y + HomePlacer.HOME_RADIUS
		assert_eq(blocked[below * m.width + d.x] if below < m.height else 1, 1)
	assert_eq(blocked[20 * m.width + 32], 0, "map centre is free")


func test_placement_is_deterministic() -> void:
	var a: SeaMap = _place(4, 9)[0]
	var b: SeaMap = _place(4, 9)[0]
	assert_eq(StateHash.of(a.to_dict()), StateHash.of(b.to_dict()))


func test_islands_never_touch_a_home_island() -> void:
	for s: int in range(1, 61):
		var size: Vector2i = SeaMap.size_for(4)
		var m: SeaMap = SeaMap.create(size.x, size.y)
		m.captain_count = 4
		var rng := SeededRandom.new(s)
		var blocked: PackedByteArray = HomePlacer.place(m, rng)
		var island_tiles: Array[Vector2i] = []
		for y: int in m.height:
			for x: int in m.width:
				if not m.is_sailable(Vector2i(x, y)):
					island_tiles.append(Vector2i(x, y))
		assert_true(IslandPlacer.place(m, rng, blocked))
		for isl: IslandSite in m.islands:
			for t: Vector2i in isl.tiles:
				for e: Vector2i in island_tiles:
					assert_gt(maxi(absi(t.x - e.x), absi(t.y - e.y)), 1, "seed %d: island %d touches island" % [s, isl.id])


func test_island_cells_and_their_surround_are_blocked() -> void:
	var r: Array = _place(4, 12)
	var m: SeaMap = r[0]
	var blocked: PackedByteArray = r[1]
	for y: int in m.height:
		for x: int in m.width:
			if not m.is_sailable(Vector2i(x, y)):
				assert_eq(blocked[y * m.width + x], 1)


func test_dock_is_sea_beside_the_island_or_at_the_end_of_a_straight_pier() -> void:
	var piers: int = 0
	for s: int in 40:
		var m: SeaMap = _place(4, s)[0]
		for slot: int in m.home_docks.size():
			var d: Vector2i = m.home_docks[slot]
			var pier: Array = m.home_piers[slot]
			assert_true(m.is_sailable(d))
			var start: Vector2i = d if pier.is_empty() else pier[0]
			var land: int = 0
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not m.is_sailable(start + o) and m.in_bounds(start + o):
					land += 1
			assert_gte(land, 1, "seed %d slot %d: the dock or its pier touches the island" % [s, slot])
			assert_lte(pier.size(), MapRules.DOCK_MAX_SHIFT)
			if not pier.is_empty():
				piers += 1
				var step: Vector2i = d - pier[pier.size() - 1]
				assert_eq(absi(step.x) + absi(step.y), 1)
				for i: int in pier.size():
					assert_true(m.is_sailable(pier[i]))
					assert_eq(pier[i] + step * (pier.size() - i), d, "straight")
	assert_gt(piers, 0, "some docks needed a pier")


func test_home_docks_have_an_approach_cell_after_fitting() -> void:
	for s: int in 40:
		var m: SeaMap = _place(4, s)[0]
		for slot: int in m.home_docks.size():
			var pier: Array[Vector2i] = []
			pier.assign(m.home_piers[slot])
			assert_true(DockFit.has_approach(m, m.home_docks[slot], pier), "seed %d slot %d" % [s, slot])


func test_home_waters_are_blocked_around_the_moved_dock() -> void:
	for s: int in 20:
		var r: Array = _place(4, s)
		var m: SeaMap = r[0]
		var blocked: PackedByteArray = r[1]
		for dock: Vector2i in m.home_docks:
			var edge: int = HomePlacer.ISLAND_KEEPOUT
			for dy: int in range(-edge, edge + 1):
				for dx: int in range(-edge, edge + 1):
					var c := Vector2i(dock.x + dx, dock.y + dy)
					if m.in_bounds(c) and Vector2i(dx, dy).length_squared() <= edge * edge:
						assert_eq(blocked[c.y * m.width + c.x], 1, "seed %d: %s near moved dock %s" % [s, c, dock])
