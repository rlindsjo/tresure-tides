extends GutTest


func test_stats_match_the_spec_table() -> void:
	assert_eq(ShipClass.speed(ShipClass.Kind.SLOOP), 3.5)
	assert_eq(ShipClass.speed(ShipClass.Kind.BRIGANTINE), 2.8)
	assert_eq(ShipClass.speed(ShipClass.Kind.GALLEON), 2.2)
	assert_eq(ShipClass.cargo_slots(ShipClass.Kind.SLOOP), 3)
	assert_eq(ShipClass.cargo_slots(ShipClass.Kind.BRIGANTINE), 6)
	assert_eq(ShipClass.cargo_slots(ShipClass.Kind.GALLEON), 10)
	assert_eq(ShipClass.turn_rate(ShipClass.Kind.SLOOP), 4.0)
	assert_eq(ShipClass.turn_rate(ShipClass.Kind.BRIGANTINE), 2.5)
	assert_eq(ShipClass.turn_rate(ShipClass.Kind.GALLEON), 1.5)


func test_cannons_grow_with_ship_size() -> void:
	assert_eq(ShipClass.cannons(ShipClass.Kind.SLOOP), 1)
	assert_eq(ShipClass.cannons(ShipClass.Kind.BRIGANTINE), 2)
	assert_eq(ShipClass.cannons(ShipClass.Kind.GALLEON), 3)


func test_is_valid_rejects_unknown_kinds() -> void:
	assert_true(ShipClass.is_valid(ShipClass.Kind.GALLEON))
	assert_false(ShipClass.is_valid(-1))
	assert_false(ShipClass.is_valid(3))
