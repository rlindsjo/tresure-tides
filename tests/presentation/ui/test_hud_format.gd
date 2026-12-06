extends GutTest


func test_time_text_shows_minutes_and_seconds() -> void:
	assert_eq(HudFormat.time_text(300 * 20, 0), "5:00")
	assert_eq(HudFormat.time_text(300 * 20, 20 * 61), "3:59")


func test_time_text_rounds_partial_seconds_up() -> void:
	assert_eq(HudFormat.time_text(100, 99), "0:01")
	assert_eq(HudFormat.time_text(100, 81), "0:01")
	assert_eq(HudFormat.time_text(100, 80), "0:01")
	assert_eq(HudFormat.time_text(100, 79), "0:02")


func test_time_text_is_zero_at_the_end_and_never_negative() -> void:
	assert_eq(HudFormat.time_text(100, 100), "0:00")
	assert_eq(HudFormat.time_text(100, 250), "0:00")


func test_time_text_pads_seconds() -> void:
	assert_eq(HudFormat.time_text(20 * 65, 0), "1:05")


func test_cargo_slots_fill_then_pad_with_empty() -> void:
	var ship := Ship.new()
	ship.ship_class = ShipClass.Kind.SLOOP
	ship.cargo = ["fish", "wood"] as Array[String]
	assert_eq(HudFormat.cargo_slots(ship), ["fish", "wood", "empty"] as Array[String])


func test_cargo_slots_follow_the_ship_class_capacity() -> void:
	var ship := Ship.new()
	ship.ship_class = ShipClass.Kind.GALLEON
	assert_eq(HudFormat.cargo_slots(ship).size(), 10)
	ship.ship_class = ShipClass.Kind.BRIGANTINE
	assert_eq(HudFormat.cargo_slots(ship).size(), 6)


func test_cargo_slots_of_a_full_ship_has_no_empty() -> void:
	var ship := Ship.new()
	ship.cargo = ["wood", "wood", "fish"] as Array[String]
	assert_does_not_have(HudFormat.cargo_slots(ship), "empty")


func test_amounts_text_skips_zero_and_says_nothing_when_all_zero() -> void:
	assert_eq(HudFormat.amounts_text(12, 0, 2), "12 gold, 2 fish")
	assert_eq(HudFormat.amounts_text(0, 0, 0), "nothing")


func test_cargo_slots_show_every_item_when_over_capacity() -> void:
	var ship := Ship.new()
	ship.ship_class = ShipClass.Kind.SLOOP
	ship.cargo = ["wood", "fish", "wood", "fish"] as Array[String]
	assert_eq(HudFormat.cargo_slots(ship).size(), 4)
