extends GutTest


func test_a_tap_on_a_ship_hits_it() -> void:
	assert_eq(ShipHitTest.pick(Vector2(100, 100), {3: Vector2(100, 100)}), 3)


func test_exactly_at_the_radius_hits() -> void:
	var at := Vector2(100.0 + ShipHitTest.SELECT_RADIUS_PX, 100.0)
	assert_eq(ShipHitTest.pick(at, {3: Vector2(100, 100)}), 3)


func test_just_beyond_the_radius_misses() -> void:
	var at := Vector2(100.0 + ShipHitTest.SELECT_RADIUS_PX + 0.5, 100.0)
	assert_eq(ShipHitTest.pick(at, {3: Vector2(100, 100)}), -1)


func test_the_nearest_of_two_wins() -> void:
	var ships: Dictionary = {3: Vector2(100, 100), 7: Vector2(130, 100)}
	assert_eq(ShipHitTest.pick(Vector2(120, 100), ships), 7)
	assert_eq(ShipHitTest.pick(Vector2(105, 100), ships), 3)


func test_an_exact_tie_goes_to_the_lower_id() -> void:
	var ships: Dictionary = {7: Vector2(120, 100), 3: Vector2(100, 100)}
	assert_eq(ShipHitTest.pick(Vector2(110, 100), ships), 3)


func test_no_ships_gives_none() -> void:
	assert_eq(ShipHitTest.pick(Vector2(1, 1), {}), -1)
