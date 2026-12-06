extends GutTest
## CrewTrip: the landing party's walk to inland treasure and back.

const DIG: int = Ship.ActionKind.DIG


func _path() -> Array[Vector2i]:
	return [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i]


func test_no_crew_unless_digging() -> void:
	assert_eq(CrewTrip.reach(Ship.ActionKind.FETCH, 5, 40), -1.0)
	assert_eq(CrewTrip.reach(Ship.ActionKind.NONE, 5, 40), -1.0)
	assert_eq(CrewTrip.reach(DIG, 5, 0), -1.0)


func test_crew_walk_out_dig_and_walk_back() -> void:
	assert_eq(CrewTrip.reach(DIG, 0, 100), 0.0)
	assert_almost_eq(CrewTrip.reach(DIG, 20, 100), 0.5, 0.001)
	assert_eq(CrewTrip.reach(DIG, 50, 100), 1.0)
	assert_true(CrewTrip.is_digging(CrewTrip.reach(DIG, 50, 100)))
	assert_almost_eq(CrewTrip.reach(DIG, 80, 100), 0.5, 0.001)
	assert_eq(CrewTrip.reach(DIG, 100, 100), 0.0)
	assert_eq(CrewTrip.reach(DIG, 999, 100), 0.0)


func test_point_on_path_follows_cell_centres() -> void:
	assert_eq(CrewTrip.point_on(_path(), 0.0), Vector2(0.5, 0.5))
	assert_eq(CrewTrip.point_on(_path(), 0.25), Vector2(1.0, 0.5))
	assert_eq(CrewTrip.point_on(_path(), 1.0), Vector2(2.5, 0.5))


func test_point_on_empty_path_is_null() -> void:
	assert_null(CrewTrip.point_on([] as Array[Vector2i], 0.5))


func test_offset_is_relative_to_the_ship() -> void:
	var ship: Ship = Ship.new()
	ship.position = Vector2(0.5, 3.5)
	ship.action_kind = DIG
	ship.action_total_ticks = 100
	ship.action_progress_ticks = 50
	assert_eq(CrewTrip.offset(ship, _path()), Vector2(2.0, -3.0))


func test_no_offset_without_a_path_or_dig() -> void:
	var ship: Ship = Ship.new()
	ship.action_kind = DIG
	ship.action_total_ticks = 100
	assert_null(CrewTrip.offset(ship, [] as Array[Vector2i]))
	ship.action_kind = Ship.ActionKind.NONE
	assert_null(CrewTrip.offset(ship, _path()))
