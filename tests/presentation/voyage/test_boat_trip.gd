extends GutTest
## BoatTrip: the rowing boat's out, wait and back trip during shore actions.

const FETCH: int = Ship.ActionKind.FETCH
const SALVAGE: int = Ship.ActionKind.SALVAGE


func test_only_claim_fetch_and_salvage_use_a_boat() -> void:
	assert_true(BoatTrip.uses_boat(Ship.ActionKind.CLAIM))
	assert_true(BoatTrip.uses_boat(FETCH))
	assert_true(BoatTrip.uses_boat(SALVAGE))
	assert_false(BoatTrip.uses_boat(Ship.ActionKind.DIG))
	assert_false(BoatTrip.uses_boat(Ship.ActionKind.BANK))
	assert_false(BoatTrip.uses_boat(Ship.ActionKind.NONE))


func test_no_boat_without_an_action_or_total() -> void:
	assert_eq(BoatTrip.reach(Ship.ActionKind.NONE, 5, 40), -1.0)
	assert_eq(BoatTrip.reach(FETCH, 5, 0), -1.0)


func test_boat_starts_at_the_ship_reaches_shore_waits_and_returns() -> void:
	assert_eq(BoatTrip.reach(FETCH, 0, 40), 0.0)
	assert_almost_eq(BoatTrip.reach(FETCH, 6, 40), 0.5, 0.001)
	assert_eq(BoatTrip.reach(FETCH, 12, 40), 1.0)
	assert_eq(BoatTrip.reach(FETCH, 20, 40), 1.0)
	assert_almost_eq(BoatTrip.reach(FETCH, 34, 40), 0.5, 0.001)
	assert_eq(BoatTrip.reach(FETCH, 40, 40), 0.0)


func test_progress_beyond_total_is_clamped() -> void:
	assert_eq(BoatTrip.reach(SALVAGE, 99, 60), 0.0)


func test_offset_points_from_ship_to_the_action_tile() -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(10, 3),
		[Vector2i(1, 1), Vector2i(8, 1)] as Array[Vector2i], [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP] as Array[int])
	var state: VoyageState = v.get_state()
	var ship: Ship = state.ships[0]
	ship.position = Vector2(2.5, 1.5)
	ship.action_kind = FETCH
	ship.action_total_ticks = 40
	ship.action_tile = Vector2i(4, 1)
	ship.action_progress_ticks = 20
	var off: Variant = BoatTrip.offset(state, ship)
	assert_not_null(off)
	assert_almost_eq(off, Vector2(BoatTrip.SAND_EDGE_TILES - BoatTrip.BOW_TILES, 0.0), Vector2(0.001, 0.001))
	ship.action_progress_ticks = 0
	assert_eq(BoatTrip.offset(state, ship), Vector2.ZERO)


func test_no_offset_when_the_target_tile_is_missing() -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(10, 3),
		[Vector2i(1, 1), Vector2i(8, 1)] as Array[Vector2i], [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP] as Array[int])
	var ship: Ship = v.get_state().ships[0]
	ship.action_kind = SALVAGE
	ship.action_total_ticks = 60
	ship.action_progress_ticks = 30
	assert_null(BoatTrip.offset(v.get_state(), ship))


func test_boat_turns_around_on_the_return_leg() -> void:
	assert_false(BoatTrip.is_returning(FETCH, 50, 100))
	assert_true(BoatTrip.is_returning(FETCH, 80, 100))
	assert_false(BoatTrip.is_returning(Ship.ActionKind.DIG, 80, 100))
	var out: float = BoatTrip.heading(Vector2(4, 0), false)
	var back: float = BoatTrip.heading(Vector2(4, 0), true)
	assert_almost_eq(out, 0.0, 0.001)
	assert_almost_eq(absf(back), PI, 0.001)
	assert_almost_eq(BoatTrip.heading(Vector2(0, 3), true), -PI / 2.0, 0.001)


func test_landing_offset_straight_stops_with_the_bow_at_the_sand_edge() -> void:
	var off: Vector2 = BoatTrip.landing_offset(Vector2(3.0, 0.0))
	assert_almost_eq(off.x + BoatTrip.BOW_TILES, BoatTrip.SAND_EDGE_TILES, 0.001)
	assert_almost_eq(off.y, 0.0, 0.001)


func test_landing_offset_diagonal_keeps_direction_and_goes_further() -> void:
	var off: Vector2 = BoatTrip.landing_offset(Vector2(3.0, 3.0))
	assert_almost_eq(off.x, off.y, 0.001)
	assert_gt(off.length(), BoatTrip.landing_offset(Vector2(3.0, 0.0)).length())


func test_landing_offset_never_passes_the_target() -> void:
	assert_eq(BoatTrip.landing_offset(Vector2(0.2, 0.0)), Vector2(0.2, 0.0))
	assert_eq(BoatTrip.landing_offset(Vector2.ZERO), Vector2.ZERO)
