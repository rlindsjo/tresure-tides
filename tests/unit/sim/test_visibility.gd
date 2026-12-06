extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP


func _state(w: int = 30, h: int = 20) -> VoyageState:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(w, h),
		[Vector2i(0, 0), Vector2i(w - 1, h - 1), Vector2i(0, h - 1)] as Array[Vector2i],
		[SLOOP, SLOOP, SLOOP] as Array[int])
	return v.get_state()


func _place(s: VoyageState, captain_id: int, pos: Vector2) -> void:
	s.first_ship_of(captain_id).position = pos


func test_can_see_a_point_inside_the_vision() -> void:
	var s: VoyageState = _state()
	_place(s, 1, Vector2(10.0, 10.0))
	assert_true(Visibility.can_see(s, 1, Vector2(12.0, 11.0)))


func test_can_see_a_point_exactly_on_the_flat_side() -> void:
	var s: VoyageState = _state()
	_place(s, 1, Vector2(10.0, 10.0))
	assert_true(Visibility.can_see(s, 1, Vector2(15.5, 10.0)))
	assert_true(Visibility.can_see(s, 1, Vector2(10.0, 15.5)))
	assert_true(Visibility.can_see(s, 1, Vector2(15.5, 12.0)))


func test_cannot_see_a_point_just_beyond_the_flat_side() -> void:
	var s: VoyageState = _state()
	_place(s, 1, Vector2(10.0, 10.0))
	assert_false(Visibility.can_see(s, 1, Vector2(15.51, 10.0)))
	assert_false(Visibility.can_see(s, 1, Vector2(10.0, 15.51)))


func test_can_see_along_the_cut_corner_but_not_past_it() -> void:
	var s: VoyageState = _state()
	_place(s, 1, Vector2(10.5, 10.5))
	assert_true(Visibility.can_see(s, 1, Vector2(14.5, 13.5)))
	assert_false(Visibility.can_see(s, 1, Vector2(14.5, 14.5)))
	# The square corner of the old bounding box is out of sight.
	assert_false(Visibility.can_see(s, 1, Vector2(15.5, 15.5)))


func test_can_see_agrees_with_the_fog_reveal_for_a_grid_of_offsets() -> void:
	var s: VoyageState = _state(40, 40)
	var pos := Vector2(20.3, 19.8)
	_place(s, 1, pos)
	s.get_captain(1).fog.fill(0)
	FogSystem.reveal(s.get_captain(1), s.map, pos)
	for y: int in 40:
		for x: int in 40:
			var cell := Vector2i(x, y)
			assert_eq(Visibility.is_revealed(s, 1, cell),
				Visibility.can_see(s, 1, Vector2(cell) + Vector2(0.5, 0.5)),
				"cell %s" % cell)


func test_a_captain_always_sees_its_own_ship() -> void:
	var s: VoyageState = _state()
	_place(s, 1, Vector2(3.5, 4.5))
	assert_true(Visibility.can_see(s, 1, s.first_ship_of(1).position))
	var own: Array[Ship] = Visibility.visible_ships(s, 1)
	assert_true(own.has(s.first_ship_of(1)))


func test_unknown_viewer_sees_nothing() -> void:
	var s: VoyageState = _state()
	assert_false(Visibility.can_see(s, 999, Vector2(0.5, 0.5)))
	assert_eq(Visibility.visible_ships(s, 999).size(), 0)
	assert_false(Visibility.is_revealed(s, 999, Vector2i(0, 0)))


func test_visible_ships_lists_only_rivals_within_vision() -> void:
	var s: VoyageState = _state()
	_place(s, 1, Vector2(10.0, 10.0))
	_place(s, 2, Vector2(14.0, 10.0))
	_place(s, 3, Vector2(20.0, 10.0))
	var ships: Array[Ship] = Visibility.visible_ships(s, 1)
	assert_eq(ships.size(), 2)
	assert_eq(ships[0].captain_id, 1)
	assert_eq(ships[1].captain_id, 2)


func test_visible_ships_is_sorted_by_captain_id() -> void:
	var s: VoyageState = _state()
	_place(s, 1, Vector2(10.0, 10.0))
	_place(s, 2, Vector2(11.0, 10.0))
	_place(s, 3, Vector2(9.0, 10.0))
	# View from the last captain, with ships stored in a scrambled order.
	var reordered: Array[Ship] = [s.ships[2], s.ships[0], s.ships[1]]
	s.ships = reordered
	var ids: Array[int] = []
	for ship: Ship in Visibility.visible_ships(s, 3):
		ids.append(ship.captain_id)
	assert_eq(ids, [1, 2, 3] as Array[int])


func test_rival_at_exact_boundary_is_visible() -> void:
	var s: VoyageState = _state()
	_place(s, 1, Vector2(10.0, 10.0))
	_place(s, 2, Vector2(15.5, 10.0))
	_place(s, 3, Vector2(25.0, 10.0))
	assert_eq(Visibility.visible_ships(s, 1).size(), 2)


func test_is_revealed_reads_the_captains_fog() -> void:
	var s: VoyageState = _state()
	var cap: Captain = s.get_captain(1)
	cap.fog.fill(0)
	cap.fog[3 * s.map.width + 7] = 1
	assert_true(Visibility.is_revealed(s, 1, Vector2i(7, 3)))
	assert_false(Visibility.is_revealed(s, 1, Vector2i(3, 7)))


func test_is_revealed_is_per_captain() -> void:
	var s: VoyageState = _state()
	s.get_captain(1).fog.fill(0)
	s.get_captain(2).fog.fill(0)
	s.get_captain(1).fog[0] = 1
	assert_true(Visibility.is_revealed(s, 1, Vector2i(0, 0)))
	assert_false(Visibility.is_revealed(s, 2, Vector2i(0, 0)))


func test_is_revealed_is_false_off_the_map() -> void:
	var s: VoyageState = _state()
	s.get_captain(1).fog.fill(1)
	assert_false(Visibility.is_revealed(s, 1, Vector2i(-1, 0)))
	assert_false(Visibility.is_revealed(s, 1, Vector2i(0, -1)))
	assert_false(Visibility.is_revealed(s, 1, Vector2i(s.map.width, 0)))
	assert_false(Visibility.is_revealed(s, 1, Vector2i(0, s.map.height)))


func test_is_revealed_is_true_on_every_corner_when_fully_revealed() -> void:
	var s: VoyageState = _state()
	s.get_captain(1).fog.fill(1)
	var w: int = s.map.width - 1
	var h: int = s.map.height - 1
	for c: Vector2i in [Vector2i(0, 0), Vector2i(w, 0), Vector2i(0, h), Vector2i(w, h)]:
		assert_true(Visibility.is_revealed(s, 1, c))


func test_start_position_is_revealed_at_voyage_start() -> void:
	var s: VoyageState = _state()
	assert_true(Visibility.is_revealed(s, 1, Vector2i(0, 0)))
	assert_false(Visibility.is_revealed(s, 1, Vector2i(15, 10)))
