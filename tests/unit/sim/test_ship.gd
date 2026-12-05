extends GutTest


func _ship() -> Ship:
	var s := Ship.new()
	s.captain_id = 1
	s.ship_class = ShipClass.Kind.GALLEON
	s.position = Vector2(2.5, 3.5)
	s.heading = 1.25
	s.path = [Vector2i(3, 3), Vector2i(4, 3)] as Array[Vector2i]
	s.order_kind = Ship.OrderKind.CLAIM
	s.order_island_id = 4
	s.cargo = ["wood", "fish"] as Array[String]
	s.purse = 3
	s.action_kind = Ship.ActionKind.SALVAGE
	s.action_target_id = 8
	s.action_progress_ticks = 12
	return s


func test_cell_is_the_tile_containing_the_position() -> void:
	var s := Ship.new()
	s.position = Vector2(2.99, 0.5)
	assert_eq(s.cell(), Vector2i(2, 0))


func test_ship_without_path_is_stopped() -> void:
	var s := _ship()
	assert_false(s.is_stopped())
	s.path.clear()
	assert_true(s.is_stopped())


func test_json_round_trip_keeps_hash_and_fields() -> void:
	var s := _ship()
	var parsed: Variant = JSON.parse_string(JSON.stringify(s.to_dict(), "", true, true))
	var back: Ship = Ship.from_dict(parsed)
	assert_not_null(back)
	assert_eq(StateHash.of(back.to_dict()), StateHash.of(s.to_dict()))
	assert_eq(back.path, s.path)
	assert_eq(back.order_kind, Ship.OrderKind.CLAIM)
	assert_eq(back.order_island_id, 4)
	assert_eq(back.cargo, s.cargo)
	assert_eq(back.action_progress_ticks, 12)
	assert_false(StateHash.has_unsupported(s.to_dict()))


func test_clear_order_resets_path_and_order() -> void:
	var s := _ship()
	s.clear_order()
	assert_true(s.is_stopped())
	assert_eq(s.order_kind, Ship.OrderKind.NONE)
	assert_eq(s.order_island_id, -1)


func test_from_dict_rejects_malformed_input() -> void:
	var d: Dictionary = _ship().to_dict()
	var bad: Dictionary = d.duplicate(true)
	bad["ship_class"] = 7
	assert_null(Ship.from_dict(bad))
	bad = d.duplicate(true)
	bad["path"] = [[1]]
	assert_null(Ship.from_dict(bad))
	bad = d.duplicate(true)
	bad["cargo"] = [1]
	assert_null(Ship.from_dict(bad))
	bad = d.duplicate(true)
	bad["order"] = {"kind": 9, "island_id": 0}
	assert_null(Ship.from_dict(bad))
	bad = d.duplicate(true)
	bad["cargo"] = ["gold"]
	assert_null(Ship.from_dict(bad))
	bad = d.duplicate(true)
	bad["action"]["kind"] = 9
	assert_null(Ship.from_dict(bad))
	assert_null(Ship.from_dict({}))
