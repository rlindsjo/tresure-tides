extends GutTest


func _make() -> WreckSite:
	var w := WreckSite.new()
	w.id = 2
	w.tile = Vector2i(5, 6)
	w.landing = Vector2i(5, 5)
	w.cargo = ["wood", "fish", "wood"]
	w.gold = 3
	w.map_piece = true
	return w


func test_wreck_round_trips_through_dict() -> void:
	var r: WreckSite = WreckSite.from_dict(_make().to_dict())
	assert_eq(r.id, 2)
	assert_eq(r.tile, Vector2i(5, 6))
	assert_eq(r.landing, Vector2i(5, 5))
	assert_eq(r.cargo, ["wood", "fish", "wood"] as Array[String])
	assert_eq(r.gold, 3)
	assert_true(r.map_piece)


func test_wreck_json_round_trip_keeps_hash() -> void:
	var d: Dictionary = _make().to_dict()
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(d, "", true, true))
	assert_eq(StateHash.of(WreckSite.from_dict(parsed).to_dict()), StateHash.of(d))


func test_malformed_cell_gives_null() -> void:
	assert_null(WreckSite.from_dict({"tile": [1, 2, 3]}))
	assert_null(WreckSite.from_dict({"tile": [1, 2], "landing": "x"}))
