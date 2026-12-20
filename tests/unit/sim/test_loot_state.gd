extends GutTest
## Serialisation of the loot lists in VoyageState and mid-run snapshots.

const SLOOP: int = ShipClass.Kind.SLOOP


## Two captains, crates, two wrecks (one with a map piece), two treasure
## spots, a harbour island: every list is populated.
func _voyage() -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(14, 5),
		[Vector2i(0, 0), Vector2i(13, 4)] as Array[Vector2i])
	m.crate_points = [Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)] as Array[Vector2i]
	m.wrecks = [SimHelpers.wreck_site(1, Vector2i(6, 3), ["wood", "fish"] as Array[String], 2, true),
		SimHelpers.wreck_site(2, Vector2i(10, 1), ["fish"] as Array[String], 1)] as Array[WreckSite]
	m.wrecks[0].boat_tiles = 1  # a work plan needs a real boat trip to survive a snapshot
	m.treasure_spots = [SimHelpers.treasure_site(1, Vector2i(8, 0), Vector2i(8, 1)),
		SimHelpers.treasure_site(2, Vector2i(2, 4), Vector2i(2, 3))] as Array[TreasureSite]
	m.islands = [SimHelpers.harbour(1, Vector2i(10, 4), Vector2i(10, 3))] as Array[IslandSite]
	return SimHelpers.quiet(Voyage.create(m, 7, 60.0, [SLOOP, SLOOP] as Array[int]))


func _through_json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d, "", true, true))


func _scripted(v: Voyage) -> void:
	SimHelpers.put(v, 1, Vector2i(3, 2))  # collects a crate at tick 0
	SimHelpers.put(v, 2, Vector2i(10, 3))
	v.submit(SimHelpers.claim(v, 2, 0, 1))
	v.get_state().get_captain(1).known_treasure = [2] as Array[int]


func test_populated_state_survives_a_json_round_trip() -> void:
	var v: Voyage = _voyage()
	_scripted(v)
	SimHelpers.step_n(v, 70)
	var s: VoyageState = v.get_state()
	s.treasure[0].dug = true
	s.treasure[0].respawn_at = 900
	assert_gt(s.crates.size(), 0)
	assert_gt(s.wrecks.size(), 0)
	assert_eq(s.treasure.size(), 2)
	assert_eq(s.claims[0].owner, 2)
	var d: Dictionary = s.to_dict()
	assert_false(StateHash.has_unsupported(d))
	var back: VoyageState = VoyageState.from_dict(_through_json(d))
	assert_not_null(back)
	assert_eq(StateHash.of(back.to_dict()), StateHash.of(d))
	assert_true(back.treasure[0].dug)
	assert_eq(back.claims[0].owner, 2)
	assert_eq(back.crates[0].respawn_at, s.crates[0].respawn_at)


func test_mid_run_snapshot_continues_to_the_same_hash() -> void:
	var v: Voyage = _voyage()
	_scripted(v)
	# Ship 1 salvages the wreck at (6,3) (map piece, gold, cargo); ship 2 claims;
	# ship 1's purse/cargo are banked later after sailing home.
	SimHelpers.order_work(v, SimHelpers.put(v, 1, Vector2i(6, 3)), "wreck", 1)
	SimHelpers.step_n(v, 30)  # salvage and claim both part-way
	assert_eq(v.get_state().ships[0].action_kind, Ship.ActionKind.SALVAGE)
	assert_eq(v.get_state().ships[1].action_kind, Ship.ActionKind.CLAIM)
	var snapshot: Dictionary = _through_json(v.get_state().to_dict())
	var copy: Voyage = Voyage.from_state(VoyageState.from_dict(snapshot))
	assert_not_null(copy)
	SimHelpers.step_n(v, 60)  # the salvage with its boat trip takes 80 ticks
	v.get_state().ships[0].path = [Vector2i(0, 0)] as Array[Vector2i]
	SimHelpers.step_n(copy, 60)
	copy.get_state().ships[0].path = [Vector2i(0, 0)] as Array[Vector2i]
	# Banking happens at (0,0) once the ship is home.
	v.run_until_end()
	copy.run_until_end()
	assert_gt(v.get_state().get_captain(1).banked_gold, 0)
	assert_false(StateHash.has_unsupported(v.get_state().to_dict()))
	assert_eq(StateHash.of(copy.get_state().to_dict()), StateHash.of(v.get_state().to_dict()))


func test_snapshot_taken_while_banking_is_part_way_continues_identically() -> void:
	var v: Voyage = _voyage()
	v.get_state().ships[0].cargo = ["wood", "fish", "wood"] as Array[String]
	v.get_state().ships[0].purse = 3
	SimHelpers.step_n(v, 15)
	var copy: Voyage = Voyage.from_state(VoyageState.from_dict(_through_json(v.get_state().to_dict())))
	v.run_until_end()
	copy.run_until_end()
	assert_eq(StateHash.of(copy.get_state().to_dict()), StateHash.of(v.get_state().to_dict()))
	assert_eq(v.get_state().get_captain(1).banked_gold, 3)


func test_from_dict_rejects_malformed_loot() -> void:
	var good: Dictionary = _voyage().get_state().to_dict()
	for key: String in ["crates", "wrecks", "treasure", "claims"]:
		var bad: Dictionary = good.duplicate(true)
		bad.erase(key)
		assert_null(VoyageState.from_dict(bad), "missing " + key)
		bad = good.duplicate(true)
		bad[key] = [5]
		assert_null(VoyageState.from_dict(bad), "bad entry in " + key)
	var bad2: Dictionary = good.duplicate(true)
	bad2["crates"][0]["kind"] = "gold"
	assert_null(VoyageState.from_dict(bad2))
	bad2 = good.duplicate(true)
	bad2["crates"][0]["tile"] = [99, 99]
	assert_null(VoyageState.from_dict(bad2), "crate off the map")
	bad2 = good.duplicate(true)
	bad2["crates"].reverse()
	assert_null(VoyageState.from_dict(bad2), "crates must be sorted by id")
	bad2 = good.duplicate(true)
	bad2["wrecks"][0]["cargo"] = ["gold"]
	assert_null(VoyageState.from_dict(bad2))
	bad2 = good.duplicate(true)
	bad2["wrecks"][1]["id"] = bad2["wrecks"][0]["id"]
	assert_null(VoyageState.from_dict(bad2), "duplicate wreck id")
	bad2 = good.duplicate(true)
	bad2["wrecks"][0]["tile"] = [99, 0]
	assert_null(VoyageState.from_dict(bad2), "wreck off the map")
	bad2 = good.duplicate(true)
	bad2["wrecks"][0]["landing"] = "x"
	assert_null(VoyageState.from_dict(bad2), "wreck landing must be a cell")
	bad2 = good.duplicate(true)
	bad2["wrecks"][0].erase("landing")
	assert_null(VoyageState.from_dict(bad2), "wreck landing is required")
	bad2 = good.duplicate(true)
	bad2["treasure"][0]["access"] = [0, 99]
	assert_null(VoyageState.from_dict(bad2), "treasure off the map")
	bad2 = good.duplicate(true)
	bad2["claims"][0]["island_id"] = 42
	assert_null(VoyageState.from_dict(bad2), "claim of an unknown island")
	bad2 = good.duplicate(true)
	bad2["claims"][0]["owner"] = 9
	assert_null(VoyageState.from_dict(bad2), "claim owned by an unknown captain")
	bad2 = good.duplicate(true)
	bad2["map"]["islands"][0]["harbour"] = false
	assert_null(VoyageState.from_dict(bad2), "claim on a plain island")
	bad2 = good.duplicate(true)
	bad2["treasure"][0]["dug"] = 1
	assert_null(VoyageState.from_dict(bad2))
	bad2 = good.duplicate(true)
	bad2["claims"][0]["owner"] = "x"
	assert_null(VoyageState.from_dict(bad2))


func test_each_loot_class_round_trips_and_rejects_bad_fields() -> void:
	var c: Crate = Crate.from_dict({"id": 3, "tile": [1, 2], "landing": [1, 2], "kind": "fish",
		"respawn_at": 40.0, "beach": [1, 2], "walk_tiles": 0, "boat_tiles": 0})
	assert_eq(c.respawn_at, 40)
	assert_eq(c.kind, "fish")
	assert_false(c.is_beach())
	assert_eq(Crate.from_dict(c.to_dict()).to_dict(), c.to_dict())
	assert_null(Crate.from_dict({"id": 3, "tile": [1, 2], "landing": [1, 2], "kind": "fish"}))
	assert_null(Crate.from_dict({"id": 3, "tile": [1, 2], "kind": "fish", "respawn_at": 1}),
		"landing is required")
	var wood: Crate = Crate.from_dict({"id": 4, "tile": [1, 1], "landing": [1, 2], "kind": "wood",
		"respawn_at": -1, "beach": [1, 1], "walk_tiles": 0, "boat_tiles": 1})
	assert_true(wood.is_beach())
	var w: Wreck = Wreck.from_site(SimHelpers.wreck_site(4, Vector2i(1, 1), ["wood"] as Array[String], 2, true))
	assert_eq(Wreck.from_dict(w.to_dict()).to_dict(), w.to_dict())
	assert_null(Wreck.from_dict({"id": 1, "tile": [1, 1], "cargo": [], "gold": 1, "map_piece": 1}))
	var t: TreasureSpot = TreasureSpot.from_site(SimHelpers.treasure_site(5, Vector2i(1, 1), Vector2i(1, 2)))
	assert_eq(TreasureSpot.from_dict(t.to_dict()).to_dict(), t.to_dict())
	assert_null(TreasureSpot.from_dict({"id": 1, "tile": [1, 1], "access": [1]}))
	t.walk_tiles = 3
	t.beach = Vector2i(2, 1)
	var back: TreasureSpot = TreasureSpot.from_dict(t.to_dict())
	assert_eq([back.beach, back.walk_tiles], [Vector2i(2, 1), 3])
	var no_beach: Dictionary = t.to_dict()
	no_beach.erase("beach")
	assert_null(TreasureSpot.from_dict(no_beach))


func test_crate_from_dict_rejects_kind_that_does_not_match_its_source() -> void:
	var base: Dictionary = {"id": 1, "tile": [1, 2], "respawn_at": -1}
	var fish_on_beach: Dictionary = base.duplicate()
	fish_on_beach.merge({"landing": [1, 3], "kind": "fish"})
	assert_null(Crate.from_dict(fish_on_beach))
	var wood_at_sea: Dictionary = base.duplicate()
	wood_at_sea.merge({"landing": [1, 2], "kind": "wood"})
	assert_null(Crate.from_dict(wood_at_sea))


func test_treasure_spot_from_dict_rejects_negative_walk_tiles() -> void:
	var t: TreasureSpot = TreasureSpot.from_site(SimHelpers.treasure_site(5, Vector2i(1, 1),
		Vector2i(1, 2)))
	var d: Dictionary = t.to_dict()
	d["walk_tiles"] = -1
	assert_null(TreasureSpot.from_dict(d))
	var ic := IslandClaim.new()
	ic.island_id = 2
	ic.owner = 1
	ic.next_income_tick = 99
	assert_eq(IslandClaim.from_dict(ic.to_dict()).to_dict(), ic.to_dict())
	assert_null(IslandClaim.from_dict({"island_id": 1}))


func test_wreck_loot_rules() -> void:
	var w: Wreck = Wreck.from_site(SimHelpers.wreck_site(1, Vector2i(0, 0), ["wood"] as Array[String]))
	assert_false(w.has_loot_for(0))
	assert_true(w.has_loot_for(1))
	assert_false(w.is_empty())
	w.cargo.clear()
	assert_true(w.is_empty())
	w.map_piece = true
	assert_true(w.has_loot_for(0))


func test_ship_action_helpers() -> void:
	var s := Ship.new()
	assert_eq(s.advance_action(Ship.ActionKind.CLAIM, 4, 60), 1)
	assert_eq(s.advance_action(Ship.ActionKind.CLAIM, 4, 60), 2)
	assert_eq(s.advance_action(Ship.ActionKind.CLAIM, 5, 60), 1, "a new target restarts progress")
	assert_false(s.can_act([Ship.ActionKind.BANK] as Array[int]))
	assert_true(s.can_act([Ship.ActionKind.CLAIM] as Array[int]))
	s.clear_action()
	assert_true(s.can_act([Ship.ActionKind.BANK] as Array[int]))
	assert_eq(s.action_target_id, -1)
