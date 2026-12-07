extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP


func _state(ship_count: int) -> VoyageState:
	var docks: Array[Vector2i] = [Vector2i(2, 2), Vector2i(20, 2)]
	var classes: Array[int] = [SLOOP, SLOOP]
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(30, 10), docks, classes)
	var state: VoyageState = v.get_state()
	for i: int in ship_count - 1:
		var ship := Ship.new()
		ship.id = state.ids.allocate()
		ship.captain_id = 1
		ship.ship_class = SLOOP
		state.ships.append(ship)
	return state


func test_one_row_per_own_ship_numbered_in_id_order() -> void:
	var state: VoyageState = _state(3)
	var rows: Array[Dictionary] = ShipStripRows.rows(state, 1, -1)
	assert_eq(rows.size(), 3)
	assert_eq([rows[0]["number"], rows[1]["number"], rows[2]["number"]], [1, 2, 3])
	assert_lt(rows[0]["ship_id"], rows[1]["ship_id"])
	assert_lt(rows[1]["ship_id"], rows[2]["ship_id"])


func test_rivals_ships_are_not_listed() -> void:
	var state: VoyageState = _state(2)
	assert_eq(ShipStripRows.rows(state, 1, -1).size(), 2)
	assert_eq(ShipStripRows.rows(state, 2, -1).size(), 1)


func test_only_the_selected_ship_is_marked() -> void:
	var state: VoyageState = _state(2)
	var second: int = state.ships_of(1)[1].id
	var rows: Array[Dictionary] = ShipStripRows.rows(state, 1, second)
	assert_false(rows[0]["selected"])
	assert_true(rows[1]["selected"])


func test_row_carries_cargo_capacity_purse_and_captain_colour() -> void:
	var state: VoyageState = _state(1)
	var ship: Ship = state.first_ship_of(1)
	ship.cargo = ["wood"] as Array[String]
	ship.purse = 7
	var row: Dictionary = ShipStripRows.rows(state, 1, ship.id)[0]
	assert_eq(row["cargo"], 1)
	assert_eq(row["capacity"], ShipClass.cargo_slots(SLOOP))
	assert_eq(row["purse"], 7)
	assert_eq(row["color"], ViewConstants.slot_color(state.get_captain(1).slot))
	assert_eq(ShipStripRows.cargo_text(row), "1/%d" % ShipClass.cargo_slots(SLOOP))


func test_rows_carry_paint_coverage_and_drenched() -> void:
	var state: VoyageState = _state(1)
	var ship: Ship = state.first_ship_of(1)
	ship.paint_coverage = 50
	var row: Dictionary = ShipStripRows.rows(state, 1, -1)[0]
	assert_eq(row["coverage"], 50)
	assert_false(row["drenched"])
	ship.drenched_ticks = 10
	assert_true(ShipStripRows.rows(state, 1, -1)[0]["drenched"])


func test_unknown_captain_has_no_rows() -> void:
	assert_eq(ShipStripRows.rows(_state(1), 99, -1).size(), 0)
