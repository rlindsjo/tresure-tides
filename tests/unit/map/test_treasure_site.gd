extends GutTest


func _make() -> TreasureSite:
	var s := TreasureSite.new()
	s.id = 9
	s.tile = Vector2i(3, 3)
	s.access = Vector2i(3, 1)
	s.beach = Vector2i(3, 2)
	s.walk_tiles = 1
	return s


func test_treasure_round_trips_through_dict() -> void:
	var r: TreasureSite = TreasureSite.from_dict(_make().to_dict())
	assert_eq(r.id, 9)
	assert_eq(r.tile, Vector2i(3, 3))
	assert_eq(r.access, Vector2i(3, 1))
	assert_eq(r.beach, Vector2i(3, 2))
	assert_eq(r.walk_tiles, 1)


func test_treasure_json_round_trip_keeps_hash() -> void:
	var d: Dictionary = _make().to_dict()
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(d, "", true, true))
	assert_eq(StateHash.of(TreasureSite.from_dict(parsed).to_dict()), StateHash.of(d))


func test_malformed_cell_gives_null() -> void:
	assert_null(TreasureSite.from_dict({"access": "x"}))
	assert_null(TreasureSite.from_dict({"beach": [1]}))


func test_treasure_keeps_boat_tiles_through_dict_and_json() -> void:
	var t := TreasureSite.new()
	t.boat_tiles = 4
	assert_eq(TreasureSite.from_dict(t.to_dict()).boat_tiles, 4)
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(t.to_dict(), "", true, true))
	assert_eq(TreasureSite.from_dict(parsed).boat_tiles, 4)


func test_missing_or_bad_boat_tiles_gives_null() -> void:
	var d: Dictionary = TreasureSite.new().to_dict()
	d.erase("boat_tiles")
	assert_null(TreasureSite.from_dict(d))
	for bad: Variant in [-1, 2.5, "x", null]:
		d["boat_tiles"] = bad
		assert_null(TreasureSite.from_dict(d), "boat_tiles %s" % [bad])
