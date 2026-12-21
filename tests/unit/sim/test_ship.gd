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


func _planned_ship() -> Ship:
	var ship := Ship.new()
	ship.id = 5
	ship.captain_id = 1
	ship.order_kind = Ship.OrderKind.WORK
	var plan := WorkPlan.new()
	plan.site_kind = "treasure"
	plan.site_id = 3
	plan.stop = Vector2i(6, 4)
	plan.beach = Vector2i(8, 5)
	plan.boat_tiles = 2
	plan.walk_tiles = 3
	ship.work = plan
	return ship


func _through_json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d, "", true, true))


func test_ship_work_plan_round_trips_and_old_ship_dicts_load() -> void:
	var ship: Ship = _planned_ship()
	var d: Dictionary = _through_json(ship.to_dict())
	var back: Ship = Ship.from_dict(d)
	assert_not_null(back)
	assert_eq(back.order_kind, Ship.OrderKind.WORK)
	assert_eq([back.work.site_kind, back.work.site_id, back.work.stop, back.work.beach,
		back.work.boat_tiles, back.work.walk_tiles],
		["treasure", 3, Vector2i(6, 4), Vector2i(8, 5), 2, 3])
	assert_eq(StateHash.of(back.to_dict()), StateHash.of(ship.to_dict()))
	# Without a plan the key is absent, so a snapshot from before M2e loads as it was.
	var plain := Ship.new()
	plain.id = 6
	var plain_dict: Dictionary = plain.to_dict()
	assert_false(plain_dict["order"].has("work"))
	var old: Ship = Ship.from_dict(_through_json(plain_dict))
	assert_not_null(old)
	assert_null(old.work)
	assert_ne(StateHash.of(ship.to_dict()), StateHash.of(plain.to_dict()), "the plan is hashed")


func test_ship_from_dict_rejects_work_without_plan_plan_without_work_and_bad_cells() -> void:
	var good: Dictionary = _through_json(_planned_ship().to_dict())
	assert_not_null(Ship.from_dict(good))
	var no_plan: Dictionary = good.duplicate(true)
	no_plan["order"].erase("work")
	assert_null(Ship.from_dict(no_plan), "WORK without a plan")
	var no_work: Dictionary = good.duplicate(true)
	no_work["order"]["kind"] = Ship.OrderKind.SAIL
	assert_null(Ship.from_dict(no_work), "a plan without WORK")
	var changes: Array = [["site_kind", "fish"], ["boat_tiles", 0], ["boat_tiles", 5],
		["walk_tiles", -1], ["stop", [-1, 3]], ["beach", [4, -2]], ["stop", [1]],
		["site_id", "x"], ["site_id", 1.5]]
	for change: Array in changes:
		var bad: Dictionary = good.duplicate(true)
		bad["order"]["work"][change[0]] = change[1]
		assert_null(Ship.from_dict(bad), "rejects %s" % [change])
	var out_of_order: Dictionary = good.duplicate(true)
	out_of_order["order"]["kind"] = 4
	assert_null(Ship.from_dict(out_of_order), "unknown order kind")


func test_work_order_kind_value_is_appended_after_claim() -> void:
	assert_eq(Ship.OrderKind.NONE, 0)
	assert_eq(Ship.OrderKind.SAIL, 1)
	assert_eq(Ship.OrderKind.CLAIM, 2)
	assert_eq(Ship.OrderKind.WORK, 3)


func test_clear_order_drops_the_work_plan() -> void:
	var ship: Ship = _planned_ship()
	ship.clear_order()
	assert_null(ship.work)
	assert_eq(ship.order_kind, Ship.OrderKind.NONE)


func test_voyage_state_rejects_a_plan_off_the_map() -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(12, 3), [Vector2i(0, 1)] as Array[Vector2i],
		[ShipClass.Kind.SLOOP] as Array[int])
	var ship: Ship = v.get_state().ships[0]
	ship.order_kind = Ship.OrderKind.WORK
	ship.work = _planned_ship().work
	assert_null(VoyageState.from_dict(_through_json(v.get_state().to_dict())), "(6,4) is off a 12x3 map")
	ship.work.stop = Vector2i(5, 1)
	ship.work.beach = Vector2i(5, 0)
	assert_not_null(VoyageState.from_dict(_through_json(v.get_state().to_dict())))
