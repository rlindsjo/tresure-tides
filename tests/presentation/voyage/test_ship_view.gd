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
	sv.setup(r, _art, captain_id)
	return sv


func test_the_players_ship_is_always_shown() -> void:
	var r := _setup(28)
	assert_true(_view(r, r.player_captain_id).visible)


func test_a_rival_inside_the_reveal_radius_is_shown() -> void:
	var r := _setup(5)  # 4 tiles away
	assert_true(_view(r, _rival(r)).visible)


func test_a_rival_beyond_the_reveal_radius_is_hidden() -> void:
	var r := _setup(10)  # 9 tiles away
	assert_false(_view(r, _rival(r)).visible)


func test_rival_visibility_toggles_as_it_moves_in_and_out_of_range() -> void:
	var r := _setup(10)
	var sv := _view(r, _rival(r))
	assert_false(sv.visible)
	r.voyage.get_state().get_ship(_rival(r)).position = Vector2(3.5, 1.5)
	r._record_previous()
	sv.refresh()
	assert_true(sv.visible)
	r.voyage.get_state().get_ship(_rival(r)).position = Vector2(20.5, 1.5)
	r._record_previous()
	sv.refresh()
	assert_false(sv.visible)


func test_a_shown_ship_is_placed_at_its_position_in_pixels() -> void:
	var r := _setup(28)
	var sv := _view(r, r.player_captain_id)
	assert_eq(sv.position, Vector2(1.5, 1.5) * float(ViewConstants.TILE_PX))


func test_no_action_means_no_progress() -> void:
	assert_eq(ShipView.action_fraction(Ship.ActionKind.NONE, 5), 0.0)


func test_salvage_and_dig_progress_over_the_work_ticks() -> void:
	var half: int = SalvageSystem.WORK_TICKS / 2
	assert_almost_eq(ShipView.action_fraction(Ship.ActionKind.SALVAGE, half), 0.5, 0.001)
	assert_almost_eq(ShipView.action_fraction(Ship.ActionKind.DIG, half), 0.5, 0.001)


func test_claim_and_bank_progress_use_their_own_lengths() -> void:
	assert_almost_eq(ShipView.action_fraction(Ship.ActionKind.CLAIM, ClaimSystem.CLAIM_TICKS / 4), 0.25, 0.001)
	assert_almost_eq(ShipView.action_fraction(Ship.ActionKind.BANK, BankingSystem.ITEM_TICKS / 2), 0.5, 0.001)


func test_progress_is_clamped_to_one() -> void:
	assert_eq(ShipView.action_fraction(Ship.ActionKind.BANK, 999), 1.0)


func test_progress_fraction_reads_the_ships_action() -> void:
	var r := _setup(28)
	var ship: Ship = r.voyage.get_state().get_ship(r.player_captain_id)
	ship.action_kind = Ship.ActionKind.SALVAGE
	ship.action_progress_ticks = SalvageSystem.WORK_TICKS / 3
	var sv := _view(r, r.player_captain_id)
	assert_almost_eq(sv.progress_fraction(), 1.0 / 3.0, 0.02)
