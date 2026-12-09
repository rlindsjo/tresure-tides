extends GutTest


func _tiles(cells: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Variant in cells:
		out.append(c)
	return out


## A 1x1 island at (10,10) inside a rock ring at Chebyshev distance 2 with one
## gap in the north side at (10,8): every cell beside the island is closed in
## that pocket, so a dock there has no approach cell.
func _pocket(corridor: int = 0) -> SeaMap:
	var m: SeaMap = SeaMap.create(21, 21)
	m.set_kind(Vector2i(10, 10), TileKind.Kind.SAND)
	for i: int in range(8, 13):
		for edge: Vector2i in [Vector2i(i, 8), Vector2i(i, 12), Vector2i(8, i), Vector2i(12, i)]:
			m.set_kind(edge, TileKind.Kind.ROCK)
	m.set_kind(Vector2i(10, 8), TileKind.Kind.SEA)
	for y: int in range(8 - corridor, 8):  # a 1 wide corridor running north from the gap
		m.set_kind(Vector2i(9, y), TileKind.Kind.ROCK)
		m.set_kind(Vector2i(11, y), TileKind.Kind.ROCK)
	return m


func test_a_dock_with_an_approach_cell_stays_where_it_is() -> void:
	var m: SeaMap = SeaMap.create(15, 15)
	m.set_kind(Vector2i(7, 7), TileKind.Kind.SAND)
	var fit: DockFit.Fit = DockFit.fit(m, _tiles([Vector2i(7, 7)]), Vector2i(7, 8))
	assert_eq(fit.dock, Vector2i(7, 8))
	assert_true(fit.pier.is_empty())


func test_dock_fit_moves_a_dock_with_no_approach_and_keeps_the_pier_straight() -> void:
	var m: SeaMap = _pocket()
	var tiles: Array[Vector2i] = _tiles([Vector2i(10, 10)])
	assert_false(DockFit.has_approach(m, Vector2i(10, 9), [] as Array[Vector2i]), "no approach at the first choice")
	var fit: DockFit.Fit = DockFit.fit(m, tiles, Vector2i(10, 9))
	assert_not_null(fit)
	assert_eq(fit.dock, Vector2i(10, 7))
	assert_eq(fit.pier, [Vector2i(10, 9), Vector2i(10, 8)] as Array[Vector2i])
	# Straight, one orthogonal step per cell, starting beside the island.
	var line: Array[Vector2i] = fit.pier.duplicate()
	line.append(fit.dock)
	for i: int in range(1, line.size()):
		assert_eq(line[i] - line[i - 1], Vector2i(0, -1))
	assert_eq(line[0], Vector2i(10, 9))
	assert_lte(fit.pier.size(), MapRules.DOCK_MAX_SHIFT)
	# On the map the pier is closed and the dock is reachable through its approach cell.
	m.home_docks = [fit.dock] as Array[Vector2i]
	m.home_piers = [fit.pier]
	assert_false(Passability.is_open(m, Vector2i(10, 8)))
	assert_true(Passability.is_open(m, fit.dock))
	assert_true(DockFit.has_approach(m, fit.dock, fit.pier))


func test_dock_fit_fails_beyond_max_shift() -> void:
	var m: SeaMap = _pocket(8)  # the corridor is closed all the way out
	assert_null(DockFit.fit(m, _tiles([Vector2i(10, 10)]), Vector2i(10, 9)))
	assert_true(DockFit.options(m, _tiles([Vector2i(10, 10)])).is_empty())


func test_dock_fit_never_moves_farther_than_the_max_shift_from_the_first_choice() -> void:
	var m: SeaMap = _pocket()
	var fit: DockFit.Fit = DockFit.fit(m, _tiles([Vector2i(10, 10)]), Vector2i(10, 9))
	var d: Vector2i = (fit.dock - Vector2i(10, 9)).abs()
	assert_lte(maxi(d.x, d.y), MapRules.DOCK_MAX_SHIFT)
	assert_null(DockFit.fit(m, _tiles([Vector2i(10, 10)]), Vector2i(10, 2)), "a first choice far away is out of reach")


func test_dock_fit_picks_the_nearest_then_lowest_y_then_x() -> void:
	var m: SeaMap = SeaMap.create(15, 15)
	m.set_kind(Vector2i(7, 7), TileKind.Kind.SAND)
	m.set_kind(Vector2i(8, 8), TileKind.Kind.ROCK)  # closes the approach cells of (7,8) and (8,7)... and more
	var fit: DockFit.Fit = DockFit.fit(m, _tiles([Vector2i(7, 7)]), Vector2i(8, 7))
	assert_not_null(fit)
	assert_true(DockFit.has_approach(m, fit.dock, fit.pier))
	for other: DockFit.Fit in DockFit.options(m, _tiles([Vector2i(7, 7)])):
		var near_fit: int = maxi(absi(fit.dock.x - 8), absi(fit.dock.y - 7))
		var near_other: int = maxi(absi(other.dock.x - 8), absi(other.dock.y - 7))
		assert_true(near_fit <= near_other or fit.dock == other.dock or near_other > MapRules.DOCK_MAX_SHIFT)


func test_forbidden_cells_are_never_used() -> void:
	var m: SeaMap = SeaMap.create(15, 15)
	m.set_kind(Vector2i(7, 7), TileKind.Kind.SAND)
	var forbidden: Dictionary = {Vector2i(7, 8): true}
	var fit: DockFit.Fit = DockFit.fit(m, _tiles([Vector2i(7, 7)]), Vector2i(7, 8), forbidden)
	assert_ne(fit.dock, Vector2i(7, 8))
	for opt: DockFit.Fit in DockFit.options(m, _tiles([Vector2i(7, 7)]), forbidden):
		assert_ne(opt.dock, Vector2i(7, 8))


func test_options_prefer_orthogonal_contacts_and_are_sorted() -> void:
	var m: SeaMap = SeaMap.create(15, 15)
	m.set_kind(Vector2i(7, 7), TileKind.Kind.SAND)
	var options: Array[DockFit.Fit] = DockFit.options(m, _tiles([Vector2i(7, 7)]))
	assert_eq(options.size(), 4)
	var docks: Array[Vector2i] = []
	for f: DockFit.Fit in options:
		docks.append(f.dock)
		assert_true(f.pier.is_empty())
	assert_eq(docks, [Vector2i(7, 6), Vector2i(6, 7), Vector2i(8, 7), Vector2i(7, 8)] as Array[Vector2i])


func test_options_use_the_shortest_piers_when_nothing_touches() -> void:
	var m: SeaMap = _pocket()
	var options: Array[DockFit.Fit] = DockFit.options(m, _tiles([Vector2i(10, 10)]))
	assert_eq(options.size(), 1)
	assert_eq(options[0].pier.size(), 2)


func test_reach_must_reach_an_approach_cell() -> void:
	var m: SeaMap = SeaMap.create(15, 15)
	m.set_kind(Vector2i(7, 7), TileKind.Kind.SAND)
	m.home_docks = [Vector2i(0, 0)] as Array[Vector2i]
	var field: DistanceField = DistanceField.from(m, Vector2i(0, 0))
	assert_not_null(DockFit.fit(m, _tiles([Vector2i(7, 7)]), Vector2i(7, 8), {}, field))
	# Cut the sea off from the field: an unreachable approach cell does not count.
	var cut: SeaMap = SeaMap.create(15, 15)
	cut.set_kind(Vector2i(7, 7), TileKind.Kind.SAND)
	for y: int in 15:
		cut.set_kind(Vector2i(3, y), TileKind.Kind.ROCK)
	cut.home_docks = [Vector2i(0, 0)] as Array[Vector2i]
	var small: DistanceField = DistanceField.from(cut, Vector2i(0, 0))
	assert_null(DockFit.fit(cut, _tiles([Vector2i(7, 7)]), Vector2i(7, 8), {}, small))
