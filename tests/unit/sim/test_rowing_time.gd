extends GutTest
## M2d rowing time: salvage, fetch and dig add the boat trip both ways
## (spec m2d "Timings" and "T3 Simulation").

const SLOOP: int = ShipClass.Kind.SLOOP
const LANDING: Vector2i = Vector2i(5, 1)


func _voyage(map_setup: Callable) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), [Vector2i(0, 1)] as Array[Vector2i])
	map_setup.call(m)
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, 1, 60.0, [SLOOP] as Array[int]))
	v.get_state().get_captain(1).known_treasure = [1] as Array[int]
	return v


func _wreck_voyage(boat: int) -> Voyage:
	return _voyage(func(m: SeaMap) -> void:
		var w: WreckSite = SimHelpers.wreck_site(1, Vector2i(5, 0), ["wood"] as Array[String], 1,
			false, LANDING)
		w.boat_tiles = boat
		m.wrecks = [w] as Array[WreckSite])


func _crate_voyage(walk: int, boat: int) -> Voyage:
	return _voyage(func(m: SeaMap) -> void:
		var b: BeachCrateSite = SimHelpers.beach_crate_site(0, Vector2i(5, 0), LANDING)
		b.walk_tiles = walk
		b.boat_tiles = boat
		m.beach_crates = [b] as Array[BeachCrateSite])


func _dig_voyage(walk: int, boat: int) -> Voyage:
	return _voyage(func(m: SeaMap) -> void:
		var t: TreasureSite = SimHelpers.treasure_site(1, Vector2i(5, 0), LANDING, walk)
		t.boat_tiles = boat
		m.treasure_spots = [t] as Array[TreasureSite])


func test_salvage_ticks_adds_rowing_both_ways() -> void:
	assert_eq(SimConstants.salvage_ticks(1), 80)
	assert_eq(SimConstants.salvage_ticks(4), 140)


func test_fetch_ticks_adds_walk_and_rowing() -> void:
	assert_eq(SimConstants.fetch_ticks(0, 1), 60)
	assert_eq(SimConstants.fetch_ticks(2, 1), 140)
	assert_eq(SimConstants.fetch_ticks(3, 4), 240)


func test_dig_ticks_is_base_plus_walk_plus_rowing() -> void:
	assert_eq(SimConstants.dig_ticks(0, 1), 80)
	assert_eq(SimConstants.dig_ticks(4, 1), 240)
	assert_eq(SimConstants.dig_ticks(8, 4), 460)


func test_wreck_with_boat_tiles_completes_at_salvage_ticks() -> void:
	var v: Voyage = _wreck_voyage(4)
	var ship: Ship = SimHelpers.put(v, 1, LANDING)
	SimHelpers.order_work(v, ship, "wreck", 1)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 139)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED).size(), 0)
	assert_eq(ship.action_total_ticks, 140)
	events = SimHelpers.run_events(v, 1)
	assert_eq(SimHelpers.of_type(events, SalvageSystem.EVENT_WRECK_SALVAGED).size(), 1)


func test_crate_does_not_complete_one_tick_early_with_boat_tiles() -> void:
	var v: Voyage = _crate_voyage(2, 1)
	var ship: Ship = SimHelpers.put(v, 1, LANDING)
	SimHelpers.order_work(v, ship, "crate", 0)
	SimHelpers.step_n(v, 139)
	assert_true(ship.cargo.is_empty())
	assert_eq(ship.action_total_ticks, 140)
	SimHelpers.step_n(v, 1)
	assert_eq(ship.cargo, ["wood"] as Array[String])


func test_dig_with_boat_tiles_completes_at_dig_ticks() -> void:
	var v: Voyage = _dig_voyage(4, 1)
	var ship: Ship = SimHelpers.put(v, 1, LANDING)
	SimHelpers.order_work(v, ship, "treasure", 1)
	SimHelpers.step_n(v, 239)
	assert_eq(ship.purse, 0)
	SimHelpers.step_n(v, 1)
	assert_eq(ship.purse, SalvageSystem.TREASURE_GOLD)


func test_crate_from_dict_rejects_bad_boat_or_walk_tiles() -> void:
	var good: Dictionary = {"id": 4, "tile": [1, 1], "landing": [1, 2], "kind": "wood",
		"respawn_at": -1, "beach": [1, 1], "walk_tiles": 3, "boat_tiles": 4}
	assert_not_null(Crate.from_dict(good))
	for change: Array in [["boat_tiles", 5], ["boat_tiles", 0], ["walk_tiles", 4],
			["walk_tiles", -1], ["boat_tiles", -1], ["beach", [1]]]:
		var bad: Dictionary = good.duplicate()
		bad[change[0]] = change[1]
		assert_null(Crate.from_dict(bad), "rejects %s" % [change])
	var missing: Dictionary = good.duplicate()
	missing.erase("boat_tiles")
	assert_null(Crate.from_dict(missing))


func test_wreck_and_spot_from_dict_reject_bad_boat_tiles() -> void:
	var w: Dictionary = Wreck.from_site(SimHelpers.wreck_site(1, Vector2i(1, 1),
		["wood"] as Array[String])).to_dict()
	var t: Dictionary = TreasureSpot.from_site(SimHelpers.treasure_site(1, Vector2i(1, 1),
		Vector2i(1, 2))).to_dict()
	for d: Dictionary in [w, t]:
		var bad: Dictionary = d.duplicate()
		bad["boat_tiles"] = MapRules.MAX_BOAT_TILES + 1
		assert_null(Wreck.from_dict(bad) if d == w else TreasureSpot.from_dict(bad))
		bad = d.duplicate()
		bad["boat_tiles"] = -1
		assert_null(Wreck.from_dict(bad) if d == w else TreasureSpot.from_dict(bad))
		bad = d.duplicate()
		bad.erase("boat_tiles")
		assert_null(Wreck.from_dict(bad) if d == w else TreasureSpot.from_dict(bad))


func test_state_hash_changes_with_boat_tiles() -> void:
	var a: Voyage = _wreck_voyage(1)
	var b: Voyage = _wreck_voyage(2)
	assert_ne(StateHash.of(a.get_state().to_dict()), StateHash.of(b.get_state().to_dict()))


func test_ai_option_time_includes_rowing() -> void:
	assert_eq(OptionScorer.salvage_work_s(4), 140.0 / 20.0)
	assert_eq(OptionScorer.crate_work_s("wood", 3, 4), 240.0 / 20.0)
	assert_eq(OptionScorer.crate_work_s("fish", 3, 4), 0.0)
	assert_eq(OptionScorer.dig_work_s(8, 4), 460.0 / 20.0)
	assert_gt(OptionScorer.dig_work_s(2, 3), OptionScorer.dig_work_s(2, 0))


func test_observation_exposes_boat_and_walk_tiles() -> void:
	var v: Voyage = _wreck_voyage(3)
	SimHelpers.put(v, 1, LANDING)
	SimHelpers.step_n(v, 1)
	var o: Observation = Observation.build(v.get_state(), 1)
	assert_eq(o.wrecks.size(), 1)
	assert_eq(o.wrecks[0]["boat_tiles"], 3)
	var c: Voyage = _crate_voyage(2, 4)
	SimHelpers.put(c, 1, LANDING)
	SimHelpers.step_n(c, 1)
	o = Observation.build(c.get_state(), 1)
	assert_eq([o.crates[0]["walk_tiles"], o.crates[0]["boat_tiles"]], [2, 4])
	var d: Voyage = _dig_voyage(5, 2)
	o = Observation.build(d.get_state(), 1)
	assert_eq([o.treasure[0]["walk_tiles"], o.treasure[0]["boat_tiles"]], [5, 2])


func test_dropped_crate_lands_only_on_open_cells() -> void:
	var v: Voyage = _wreck_voyage(1)
	var state: VoyageState = v.get_state()
	state.map.set_kind(Vector2i(6, 1), TileKind.Kind.GRASS)
	var at := Vector2(5.5, 1.5)  # the offset spot (cell (6,2)) touches land at (6,1): not open
	var crate: DroppedCrate = DroppedCrateSystem.spawn(state, at, "fish", DroppedCrate.SOURCE_MERCHANT, -1)
	assert_eq(crate.position, at)
