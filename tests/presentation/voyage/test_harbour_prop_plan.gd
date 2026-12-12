extends GutTest
## HarbourPropPlan: deterministic, never on the flag, dock surroundings or loot.


func _island(id: int, w: int, h: int, dock: Vector2i) -> IslandSite:
	var isl := IslandSite.new()
	isl.id = id
	isl.harbour = true
	isl.dock = dock
	for y in h:
		for x in w:
			isl.tiles.append(Vector2i(10 + x, 10 + y))
	return isl


func _of_kind(plan: Array[Dictionary], kind: String) -> Array:
	return plan.filter(func(p: Dictionary) -> bool: return p["kind"] == kind)


func _land(plan: Array[Dictionary]) -> Array:
	return plan.filter(func(p: Dictionary) -> bool: return p["kind"] != HarbourPropPlan.BUOY)


func _cell_of(p: Dictionary) -> Vector2i:
	return Vector2i(floori(p["pos"].x), floori(p["pos"].y))


func test_a_roomy_island_gets_shipyard_every_land_prop_and_two_buoys() -> void:
	var isl := _island(3, 6, 6, Vector2i(9, 12))
	var plan := HarbourPropPlan.plan(isl, Vector2i(10, 12), {}, Vector2i(1, 0))
	assert_eq(_of_kind(plan, HarbourPropPlan.SHIPYARD).size(), 1)
	assert_eq(_of_kind(plan, HarbourPropPlan.BUOY).size(), 2)
	for k: String in HarbourPropPlan.LAND_PROPS:
		assert_eq(_of_kind(plan, k).size(), 1, k)


func test_plan_is_deterministic() -> void:
	var isl := _island(5, 5, 5, Vector2i(9, 12))
	var a := HarbourPropPlan.plan(isl, Vector2i(10, 12), {}, Vector2i(1, 0))
	var b := HarbourPropPlan.plan(isl, Vector2i(10, 12), {}, Vector2i(1, 0))
	assert_eq(a, b)


func test_props_avoid_flag_dock_surroundings_and_loot_and_never_share_a_tile() -> void:
	for id in 12:
		var isl := _island(id, 5, 4, Vector2i(9, 11))
		var flag := Vector2i(10, 11)
		var blocked: Dictionary = {Vector2i(14, 13): true, Vector2i(12, 12): true}
		var seen: Dictionary = {}
		for p: Dictionary in _land(HarbourPropPlan.plan(isl, flag, blocked, Vector2i(1, 0))):
			var c: Vector2i = _cell_of(p)
			assert_true(isl.tiles.has(c), "on land")
			assert_ne(c, flag)
			assert_false(blocked.has(c))
			assert_gt(maxi(absi(c.x - isl.dock.x), absi(c.y - isl.dock.y)), HarbourPropPlan.DOCK_CLEAR)
			assert_false(seen.has(c), "one prop per tile")
			seen[c] = true


func test_shipyard_is_the_free_tile_nearest_the_dock() -> void:
	var isl := _island(1, 6, 6, Vector2i(9, 12))
	var plan := HarbourPropPlan.plan(isl, Vector2i(10, 12), {}, Vector2i(1, 0))
	assert_eq(_cell_of(_of_kind(plan, HarbourPropPlan.SHIPYARD)[0]), Vector2i(11, 12))


func test_tiny_island_places_fewer_props_without_error() -> void:
	var isl := _island(2, 3, 1, Vector2i(9, 10))
	var plan := HarbourPropPlan.plan(isl, Vector2i(10, 10), {}, Vector2i(1, 0))
	assert_lt(_land(plan).size(), 5)
	assert_eq(_of_kind(plan, HarbourPropPlan.BUOY).size(), 2, "buoys always")


func test_buoys_sit_in_the_dock_cell_on_the_sea_side() -> void:
	var isl := _island(1, 4, 4, Vector2i(9, 12))
	var plan := HarbourPropPlan.plan(isl, Vector2i(10, 12), {}, Vector2i(1, 0))
	for p: Dictionary in _of_kind(plan, HarbourPropPlan.BUOY):
		assert_lt(p["pos"].x, 9.5, "west of the dock centre, away from the land")
		assert_eq(_cell_of(p), isl.dock)
