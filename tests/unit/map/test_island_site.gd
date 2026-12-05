extends GutTest


func _make() -> IslandSite:
	var s := IslandSite.new()
	s.id = 4
	s.tiles = [Vector2i(1, 2), Vector2i(2, 2)]
	s.harbour = true
	s.dock = Vector2i(0, 2)
	return s


func test_island_round_trips_through_dict() -> void:
	var r: IslandSite = IslandSite.from_dict(_make().to_dict())
	assert_eq(r.id, 4)
	assert_eq(r.tiles, [Vector2i(1, 2), Vector2i(2, 2)] as Array[Vector2i])
	assert_true(r.harbour)
	assert_eq(r.dock, Vector2i(0, 2))


func test_island_json_round_trip_keeps_hash() -> void:
	var d: Dictionary = _make().to_dict()
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(d, "", true, true))
	assert_eq(StateHash.of(IslandSite.from_dict(parsed).to_dict()), StateHash.of(d))


func test_malformed_cell_gives_null() -> void:
	assert_null(IslandSite.from_dict({"tiles": [[1]]}))


func test_malformed_dock_gives_null() -> void:
	assert_null(IslandSite.from_dict({"dock": [1]}))
