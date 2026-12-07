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
	s.action_total_ticks = 60
	s.action_landing = Vector2i(2, 3)
	s.action_tile = Vector2i(2, 2)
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


func test_action_progress_total_landing_and_tile_round_trip() -> void:
	var s := _ship()
	s.action_kind = Ship.ActionKind.FETCH
	var back: Ship = Ship.from_dict(JSON.parse_string(JSON.stringify(s.to_dict(), "", true, true)))
	assert_not_null(back)
	assert_eq(back.action_kind, Ship.ActionKind.FETCH)
	assert_eq(back.action_progress_ticks, 12)
	assert_eq(back.action_total_ticks, 60)
	assert_eq(back.action_landing, Vector2i(2, 3))
	assert_eq(back.action_tile, Vector2i(2, 2))


func test_from_dict_rejects_progress_beyond_total() -> void:
	var d: Dictionary = _ship().to_dict()
	d["action"]["progress_ticks"] = 61
	assert_null(Ship.from_dict(d))
	d["action"]["progress_ticks"] = 60
	assert_not_null(Ship.from_dict(d), "progress equal to total is fine")


func test_from_dict_rejects_malformed_action_fields() -> void:
	for key: String in ["landing", "tile"]:
		var d: Dictionary = _ship().to_dict()
		d["action"][key] = [1]
		assert_null(Ship.from_dict(d), key)
		d = _ship().to_dict()
		d["action"].erase(key)
		assert_null(Ship.from_dict(d), key)
		d = _ship().to_dict()
		d["action"][key] = [-3, 2]
		assert_null(Ship.from_dict(d), key)
	var d2: Dictionary = _ship().to_dict()
	d2["action"].erase("total_ticks")
	assert_null(Ship.from_dict(d2))
	d2 = _ship().to_dict()
	d2["action"]["progress_ticks"] = -1
	assert_null(Ship.from_dict(d2))
	d2 = _ship().to_dict()
	d2["action"]["kind"] = Ship.ActionKind.FETCH + 1
	assert_null(Ship.from_dict(d2))


func test_from_dict_rejects_an_action_without_total_or_landing() -> void:
	var d: Dictionary = _ship().to_dict()
	d["action"]["total_ticks"] = 0
	d["action"]["progress_ticks"] = 0
	assert_null(Ship.from_dict(d), "kind set but total 0")
	d = _ship().to_dict()
	d["action"]["landing"] = [-1, -1]
	assert_null(Ship.from_dict(d), "kind set but no landing")
	var idle := Ship.new()
	assert_not_null(Ship.from_dict(idle.to_dict()), "no action needs neither")


func test_clear_action_resets_total_landing_and_tile() -> void:
	var s := _ship()
	s.clear_action()
	assert_eq([s.action_progress_ticks, s.action_total_ticks], [0, 0])
	assert_eq([s.action_landing, s.action_tile], [Ship.NO_CELL, Ship.NO_CELL])


func test_advance_action_on_another_cell_starts_over() -> void:
	var s := Ship.new()
	s.position = Vector2(2.5, 2.5)
	assert_eq(s.advance_action(Ship.ActionKind.FETCH, 1, 40, Vector2i(2, 1)), 1)
	assert_eq(s.advance_action(Ship.ActionKind.FETCH, 1, 40, Vector2i(2, 1)), 2)
	s.position = Vector2(3.5, 2.5)
	assert_eq(s.advance_action(Ship.ActionKind.FETCH, 1, 40, Vector2i(2, 1)), 1)
	assert_eq(s.action_landing, Vector2i(3, 2))


func test_state_hash_changes_with_action_progress() -> void:
	var s := _ship()
	var before: String = StateHash.of(s.to_dict())
	s.action_progress_ticks += 1
	assert_ne(StateHash.of(s.to_dict()), before)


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


func test_paint_fields_round_trip_through_dict() -> void:
	var s := _ship()
	s.paint_coverage = 15
	s.paint_layers = [2, 3, 2] as Array[int]
	s.scrub_ticks = 7
	s.clean_ticks = 2
	s.drenched_ticks = 11
	var back: Ship = Ship.from_dict(s.to_dict())
	assert_not_null(back)
	assert_eq(back.paint_coverage, 15)
	assert_eq(back.paint_layers, [2, 3, 2] as Array[int])
	assert_eq([back.scrub_ticks, back.clean_ticks, back.drenched_ticks], [7, 2, 11])


func test_paint_fields_change_the_state_hash() -> void:
	var a := _ship()
	var b := _ship()
	b.drenched_ticks = 1
	assert_ne(StateHash.of(a.to_dict()), StateHash.of(b.to_dict()))


func test_can_fire_is_false_only_while_drenched() -> void:
	var s := _ship()
	assert_true(s.can_fire())
	s.drenched_ticks = 1
	assert_false(s.can_fire())
