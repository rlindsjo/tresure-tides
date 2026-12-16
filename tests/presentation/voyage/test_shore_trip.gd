extends GutTest
## ShoreTrip: the boat rows the whole water path, the pirates walk the land path.

## Row 1: ship at x=1, sea x 1..4, sand x=5, grass x 6..8. A 3-row sea map.
func _state() -> VoyageState:
	var rows: Array[String] = ["..........", ".....#ggg.", ".........."]
	var m: SeaMap = MapFixtures.from_rows(rows)
	var isl := IslandSite.new()
	isl.id = 0
	for x: int in range(5, 9):
		isl.tiles.append(Vector2i(x, 1))
	m.islands.append(isl)
	m.home_docks = [Vector2i(0, 0), Vector2i(9, 2)] as Array[Vector2i]
	return Voyage.create(m, 1, 60.0, [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP] as Array[int]).get_state()


func _ship(state: VoyageState, kind: int, total: int) -> Ship:
	var ship: Ship = state.ships[0]
	ship.position = Vector2(1.5, 1.5)
	ship.action_kind = kind
	ship.action_total_ticks = total
	return ship


func _dig_state() -> Array:
	var state: VoyageState = _state()
	var spot := TreasureSpot.new()
	spot.id = 7
	spot.tile = Vector2i(8, 1)
	spot.beach = Vector2i(5, 1)
	spot.walk_tiles = 3
	spot.boat_tiles = 3
	state.treasure.append(spot)
	var ship: Ship = _ship(state, Ship.ActionKind.DIG, SimConstants.dig_ticks(3, 3))
	ship.action_target_id = 7
	ship.action_tile = spot.tile
	return [state, ship]


func test_applies_to_salvage_fetch_and_dig_only() -> void:
	assert_true(ShoreTrip.applies(Ship.ActionKind.SALVAGE))
	assert_true(ShoreTrip.applies(Ship.ActionKind.FETCH))
	assert_true(ShoreTrip.applies(Ship.ActionKind.DIG))
	assert_false(ShoreTrip.applies(Ship.ActionKind.CLAIM))
	assert_false(ShoreTrip.applies(Ship.ActionKind.NONE))


func test_dig_boat_rows_every_boat_tile_to_the_sand_edge_and_stops() -> void:
	var s: Array = _dig_state()
	var trip: ShoreTrip = ShoreTrip.plan(s[0], s[1])
	assert_not_null(trip)
	var total: int = s[1].action_total_ticks
	# Ship at x 1.5, shore cell (4,1): three boat tiles, then the sand edge.
	assert_eq(trip.boat_position(0, total), Vector2(1.5, 1.5))
	var edge: Vector2 = trip.boat_position(total / 2, total)
	assert_between(edge.x, 3.8, 5.0, "stops near the shore, not on the sand tile")
	assert_eq(trip.boat_position(total, total), Vector2(1.5, 1.5), "back at the ship")


func test_boat_stops_off_the_drawn_sand_on_generated_maps() -> void:
	var checked: int = 0
	for seed_value: int in range(1, 6):
		var sloops: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP,
				ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP]
		var state: VoyageState = Voyage.create_from_seed(seed_value, seed_value, 4, 300.0, sloops).get_state()
		for spot: TreasureSpot in state.treasure:
			var ship: Ship = _ship(state, Ship.ActionKind.DIG, 200)
			ship.position = Vector2(spot.access) + Vector2(0.5, 0.5)
			ship.action_target_id = spot.id
			ship.action_tile = spot.tile
			var trip: ShoreTrip = ShoreTrip.plan(state, ship)
			if trip == null:
				continue
			checked += 1
			var stop: Vector2 = trip.boat_position(100, 200) * float(ViewConstants.TILE_PX)
			for outline: PackedVector2Array in CoastShape.shapes_for(state.map):
				assert_false(Geometry2D.is_point_in_polygon(stop, outline), "seed %d spot %d" % [seed_value, spot.id])
	assert_gt(checked, 0)


func test_boat_is_part_way_while_rowing_out() -> void:
	var s: Array = _dig_state()
	var trip: ShoreTrip = ShoreTrip.plan(s[0], s[1])
	var total: int = s[1].action_total_ticks
	var row_ticks: int = SimConstants.ROW_TICKS_PER_TILE * 3
	var mid: Vector2 = trip.boat_position(row_ticks / 2, total)
	assert_gt(mid.x, 1.5)
	assert_lt(mid.x, 4.5)
	assert_eq(trip.boat_position(row_ticks, total), trip.water[trip.water.size() - 1])


func test_dig_pirate_walks_from_the_beach_to_the_x_works_and_walks_back() -> void:
	var s: Array = _dig_state()
	var trip: ShoreTrip = ShoreTrip.plan(s[0], s[1])
	var total: int = s[1].action_total_ticks
	var row: int = SimConstants.ROW_TICKS_PER_TILE * 3
	var walk: int = SimConstants.WALK_TICKS_PER_TILE * 3
	assert_eq(trip.crew_position(0, total), trip.boat_position(0, total), "rides the boat")
	assert_false(trip.crew_working(row + walk - 1, total))
	assert_true(trip.crew_working(total / 2, total))
	assert_eq(trip.crew_position(total / 2, total), Vector2(8.5, 1.5), "at the X")
	var halfway: Vector2 = trip.crew_position(row + walk / 2, total)
	assert_gt(halfway.x, 5.0)
	assert_lt(halfway.x, 8.5)
	assert_false(trip.crew_working(total - row, total), "walking back before the boat leaves")
	assert_eq(trip.crew_position(total, total), Vector2(1.5, 1.5))


func test_boat_waits_at_the_shore_while_the_pirate_works() -> void:
	var s: Array = _dig_state()
	var trip: ShoreTrip = ShoreTrip.plan(s[0], s[1])
	var total: int = s[1].action_total_ticks
	assert_eq(trip.boat_position(total / 3, total), trip.boat_position(total / 2, total))
	assert_false(trip.boat_returning(total / 2, total))
	assert_true(trip.boat_returning(total - 2, total))


func test_boat_heading_points_to_the_shore_out_and_back_to_the_ship() -> void:
	var s: Array = _dig_state()
	var trip: ShoreTrip = ShoreTrip.plan(s[0], s[1])
	var total: int = s[1].action_total_ticks
	assert_almost_eq(trip.boat_heading(10, total), 0.0, 0.001)
	assert_almost_eq(absf(trip.boat_heading(total - 10, total)), PI, 0.001)


func test_phase_lengths_follow_the_scaled_total() -> void:
	var s: Array = _dig_state()
	var ship: Ship = s[1]
	ship.action_total_ticks = SimConstants.dig_ticks(3, 3) / 2  # a bonus halves the trip
	var trip: ShoreTrip = ShoreTrip.plan(s[0], ship)
	assert_eq(trip.boat_position(ship.action_total_ticks, ship.action_total_ticks), Vector2(1.5, 1.5))
	var row: int = SimConstants.ROW_TICKS_PER_TILE * 3 / 2
	assert_almost_eq(trip.boat_position(row, ship.action_total_ticks).x, trip.water[trip.water.size() - 1].x, 0.2)


func test_fetch_walks_inland_to_the_crate() -> void:
	var state: VoyageState = _state()
	var crate := Crate.new()
	crate.id = 3
	crate.tile = Vector2i(7, 1)
	crate.landing = Vector2i(1, 1)
	crate.beach = Vector2i(5, 1)
	crate.walk_tiles = 2
	crate.boat_tiles = 3
	state.crates.append(crate)
	var ship: Ship = _ship(state, Ship.ActionKind.FETCH, SimConstants.fetch_ticks(2, 3))
	ship.action_target_id = 3
	ship.action_tile = crate.tile
	var trip: ShoreTrip = ShoreTrip.plan(state, ship)
	assert_not_null(trip)
	assert_eq(trip.crew_position(ship.action_total_ticks / 2, ship.action_total_ticks), Vector2(7.5, 1.5))
	assert_false(trip.is_dig)


func test_salvage_steps_ashore_to_the_wreck_on_the_beach() -> void:
	var state: VoyageState = _state()
	var wreck := Wreck.new()
	wreck.id = 2
	wreck.tile = Vector2i(5, 1)
	wreck.landing = Vector2i(1, 1)
	wreck.boat_tiles = 3
	state.wrecks.append(wreck)
	var ship: Ship = _ship(state, Ship.ActionKind.SALVAGE, SimConstants.salvage_ticks(3))
	ship.action_target_id = 2
	ship.action_tile = wreck.tile
	var trip: ShoreTrip = ShoreTrip.plan(state, ship)
	assert_not_null(trip)
	var total: int = ship.action_total_ticks
	assert_eq(trip.crew_position(total / 2, total), Vector2(5.5, 1.5), "at the wreck")
	assert_eq(trip.crew_position(0, total), Vector2(1.5, 1.5))


func test_no_trip_when_the_site_is_gone_or_the_action_is_other() -> void:
	var state: VoyageState = _state()
	var ship: Ship = _ship(state, Ship.ActionKind.DIG, 100)
	ship.action_target_id = 99
	assert_null(ShoreTrip.plan(state, ship))
	ship.action_kind = Ship.ActionKind.BANK
	assert_null(ShoreTrip.plan(state, ship))
