extends GutTest
## CrewTrip: the landing party's walk to inland treasure and back.

const DIG: int = Ship.ActionKind.DIG


func test_shore_party_steps_out_after_the_boat_lands_and_is_back_before_it_leaves() -> void:
	var k: int = Ship.ActionKind.FETCH
	assert_eq(CrewTrip.shore_reach(k, 10, 100), -1.0)
	assert_eq(CrewTrip.shore_reach(k, 30, 100), 0.0)
	assert_eq(CrewTrip.shore_reach(k, 50, 100), 1.0)
	assert_eq(CrewTrip.shore_reach(k, 70, 100), 0.0)
	assert_eq(CrewTrip.shore_reach(k, 90, 100), -1.0)
	assert_eq(CrewTrip.shore_reach(DIG, 50, 100), -1.0)
	assert_eq(CrewTrip.shore_reach(k, 50, 0), -1.0)


func test_shore_party_walks_from_the_boat_to_the_target() -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(10, 3),
		[Vector2i(1, 1), Vector2i(8, 1)] as Array[Vector2i], [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP] as Array[int])
	var state: VoyageState = v.get_state()
	var ship: Ship = state.ships[0]
	ship.position = Vector2(2.5, 1.5)
	ship.action_kind = Ship.ActionKind.FETCH
	ship.action_total_ticks = 100
	ship.action_tile = Vector2i(4, 1)
	ship.action_progress_ticks = 30
	assert_almost_eq(CrewTrip.shore_offset(state, ship), Vector2(BoatTrip.SAND_EDGE_TILES - BoatTrip.BOW_TILES, 0.0), Vector2(0.001, 0.001))
	ship.action_progress_ticks = 50
	assert_eq(CrewTrip.shore_offset(state, ship), Vector2(2.0, 0.0))
	ship.action_progress_ticks = 10
	assert_null(CrewTrip.shore_offset(state, ship))

