extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP

var _art := VoyageArt.new()


## Two ships on a 30 x 3 sea; the rival sits `rival_x` tiles from the player.
func _setup(rival_x: int) -> VoyageRunner:
	var rows: Array[String] = SimHelpers.empty_sea(30, 3)
	var v: Voyage = SimHelpers.voyage(rows, [Vector2i(1, 1), Vector2i(28, 1)] as Array[Vector2i],
		[SLOOP, SLOOP] as Array[int])
	SimHelpers.put(v, _id(v, 0), Vector2i(1, 1))
	SimHelpers.put(v, _id(v, 1), Vector2i(rival_x, 1))
	var r := VoyageRunner.new()
	add_child_autofree(r)
	r.setup(v)
	return r


func _id(v: Voyage, slot: int) -> int:
	return v.get_state().captain_for_slot(slot).id


func _rival(r: VoyageRunner) -> int:
	return _id(r.voyage, 1)


func _view(r: VoyageRunner, captain_id: int) -> ShipView:
	var sv := ShipView.new()
	add_child_autofree(sv)
	sv.setup(r, _art, r.voyage.get_state().first_ship_of(captain_id).id)
	return sv


func test_the_players_ship_is_always_shown() -> void:
	var r := _setup(28)
	assert_true(_view(r, r.player_captain_id).visible)


func test_a_rival_inside_the_vision_is_shown() -> void:
	var r := _setup(5)  # 4 tiles away
	assert_true(_view(r, _rival(r)).visible)


func test_a_rival_beyond_the_vision_is_hidden() -> void:
	var r := _setup(10)  # 9 tiles away
	assert_false(_view(r, _rival(r)).visible)


func test_rival_visibility_toggles_as_it_moves_in_and_out_of_range() -> void:
	var r := _setup(10)
	var sv := _view(r, _rival(r))
	assert_false(sv.visible)
	r.voyage.get_state().first_ship_of(_rival(r)).position = Vector2(3.5, 1.5)
	r._record_previous()
	sv.refresh()
	assert_true(sv.visible)
	r.voyage.get_state().first_ship_of(_rival(r)).position = Vector2(20.5, 1.5)
	r._record_previous()
	sv.refresh()
	assert_false(sv.visible)


func test_a_shown_ship_is_placed_at_its_position_in_pixels() -> void:
	var r := _setup(28)
	var sv := _view(r, r.player_captain_id)
	assert_eq(sv.position, Vector2(1.5, 1.5) * float(ViewConstants.TILE_PX))


func test_no_action_means_no_progress() -> void:
	assert_eq(ShipView.action_fraction(Ship.ActionKind.NONE, 5, 60), 0.0)
	assert_eq(ShipView.action_fraction(Ship.ActionKind.SALVAGE, 5, 0), 0.0, "no total yet")


func test_progress_is_ticks_over_the_ships_own_total() -> void:
	assert_almost_eq(ShipView.action_fraction(Ship.ActionKind.SALVAGE, 30, 60), 0.5, 0.001)
	assert_almost_eq(ShipView.action_fraction(Ship.ActionKind.CLAIM, 11, 33), 1.0 / 3.0, 0.001)
	assert_almost_eq(ShipView.action_fraction(Ship.ActionKind.BANK,
		BankingSystem.ITEM_TICKS / 2, BankingSystem.ITEM_TICKS), 0.5, 0.001)


func test_progress_is_clamped_to_one() -> void:
	assert_eq(ShipView.action_fraction(Ship.ActionKind.BANK, 999, BankingSystem.ITEM_TICKS), 1.0)


func test_progress_fraction_reads_the_ships_action() -> void:
	var r := _setup(28)
	var ship: Ship = r.voyage.get_state().first_ship_of(r.player_captain_id)
	ship.action_kind = Ship.ActionKind.SALVAGE
	ship.action_total_ticks = SalvageSystem.WORK_TICKS
	ship.action_progress_ticks = SalvageSystem.WORK_TICKS / 3
	var sv := _view(r, r.player_captain_id)
	assert_almost_eq(sv.progress_fraction(), 1.0 / 3.0, 0.02)


func test_progress_fraction_follows_a_bonus_shortened_total() -> void:
	var r := _setup(28)
	var ship: Ship = r.voyage.get_state().first_ship_of(r.player_captain_id)
	ship.action_kind = Ship.ActionKind.SALVAGE
	ship.action_total_ticks = 33
	ship.action_progress_ticks = 33
	assert_eq(_view(r, r.player_captain_id).progress_fraction(), 1.0)


func test_heading_zero_points_the_bow_along_plus_x() -> void:
	var r := _setup(28)
	r.voyage.get_state().first_ship_of(r.player_captain_id).heading = 0.0
	r._record_previous()
	var sv := _view(r, r.player_captain_id)
	assert_almost_eq(sv.sprite_rotation(), ViewConstants.SHIP_ROTATION_OFFSET, 0.0001)


func test_the_first_frame_snaps_to_the_heading() -> void:
	var r := _setup(28)
	var ship: Ship = r.voyage.get_state().first_ship_of(r.player_captain_id)
	ship.heading = 1.0
	r._record_previous()
	var sv := _view(r, r.player_captain_id)
	assert_almost_eq(sv.sprite_rotation(), 1.0 + ViewConstants.SHIP_ROTATION_OFFSET, 0.0001)


func test_ease_heading_approaches_the_target_without_overshoot() -> void:
	var a: float = ShipView.ease_heading(0.0, 1.0, 0.05)
	assert_gt(a, 0.0)
	assert_lt(a, 1.0)
	assert_gt(ShipView.ease_heading(a, 1.0, 0.05), a)
	assert_almost_eq(ShipView.ease_heading(0.0, 1.0, 100.0), 1.0, 0.0001)


func test_ease_heading_with_no_time_does_not_move() -> void:
	assert_eq(ShipView.ease_heading(0.3, 2.0, 0.0), 0.3)


func test_ease_heading_takes_the_short_way_round() -> void:
	var a: float = ShipView.ease_heading(PI - 0.1, -PI + 0.1, 0.05)
	assert_gt(absf(a), PI - 0.1, "moves toward the seam, not back across zero")


func test_one_time_constant_covers_about_63_percent() -> void:
	var a: float = ShipView.ease_heading(0.0, 1.0, ShipView.HEADING_TIME_CONSTANT)
	assert_almost_eq(a, 1.0 - exp(-1.0), 0.0001)


func test_a_ninety_degree_jump_turns_part_way_in_one_frame() -> void:
	var r := _setup(28)
	var ship: Ship = r.voyage.get_state().first_ship_of(r.player_captain_id)
	var sv := _view(r, r.player_captain_id)
	ship.heading = PI / 2.0
	r._record_previous()
	sv.refresh(0.05)
	var turned: float = sv.sprite_rotation() - ViewConstants.SHIP_ROTATION_OFFSET
	assert_gt(turned, 0.0)
	assert_lt(turned, PI / 2.0)


func test_a_rival_that_reappears_snaps_to_its_heading() -> void:
	var r := _setup(10)
	var rival: Ship = r.voyage.get_state().first_ship_of(_rival(r))
	var sv := _view(r, _rival(r))
	assert_false(sv.visible)
	rival.position = Vector2(3.5, 1.5)
	rival.heading = 2.0
	r._record_previous()
	sv.refresh(0.05)
	assert_true(sv.visible)
	assert_almost_eq(sv.sprite_rotation(), 2.0 + ViewConstants.SHIP_ROTATION_OFFSET, 0.0001)
