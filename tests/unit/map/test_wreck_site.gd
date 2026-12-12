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


func test_wreck_keeps_boat_tiles_through_dict_and_json() -> void:
	var w: WreckSite = _make()
	w.boat_tiles = 3
	assert_eq(WreckSite.from_dict(w.to_dict()).boat_tiles, 3)
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(w.to_dict(), "", true, true))
	assert_eq(WreckSite.from_dict(parsed).boat_tiles, 3)


func test_missing_or_bad_boat_tiles_gives_null() -> void:
	var d: Dictionary = _make().to_dict()
	d.erase("boat_tiles")
	assert_null(WreckSite.from_dict(d), "old maps are not migrated")
	for bad: Variant in [-1, 1.5, "2", null, [1]]:
		d["boat_tiles"] = bad
		assert_null(WreckSite.from_dict(d), "boat_tiles %s" % [bad])
