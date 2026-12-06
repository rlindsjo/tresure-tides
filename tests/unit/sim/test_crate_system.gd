extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP


func _voyage(points: Array[Vector2i], docks: Array[Vector2i] = [Vector2i(0, 1)] as Array[Vector2i],
		classes: Array[int] = [SLOOP]) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3), docks)
	m.crate_points = points
	return Voyage.create(m, 1, 60.0, classes)


func test_every_crate_point_starts_with_a_crate_of_a_valid_kind() -> void:
	var pts: Array[Vector2i] = []
	for x: int in range(2, 12):
		pts.append(Vector2i(x, 0))
	var s: VoyageState = _voyage(pts).get_state()
	assert_eq(s.crates.size(), 10)
	var kinds: Dictionary = {}
	for i: int in s.crates.size():
		assert_eq(s.crates[i].id, i)
		assert_eq(s.crates[i].tile, pts[i])
		assert_true(s.crates[i].is_present())
		assert_true(Cargo.KINDS.has(s.crates[i].kind))
		kinds[s.crates[i].kind] = true
	assert_eq(kinds.size(), 2, "both kinds appear among 10 crates for this seed")


func test_ship_on_a_crate_cell_collects_it() -> void:
	var v: Voyage = _voyage([Vector2i(5, 1)] as Array[Vector2i])
	var kind: String = v.get_state().crates[0].kind
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(5, 1))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)
	assert_eq(ship.cargo, [kind] as Array[String])
	assert_eq(v.get_state().crates[0].respawn_at, 300)
	var got: Array[GameEvent] = SimHelpers.of_type(events, CrateSystem.EVENT_CRATE_COLLECTED)
	assert_eq(got.size(), 1)
	assert_eq(got[0].tick, 0)
	assert_eq(got[0].data["crate_id"], 0)
	assert_eq(got[0].data["kind"], kind)


func test_ship_one_cell_away_does_not_collect() -> void:
	var v: Voyage = _voyage([Vector2i(5, 1)] as Array[Vector2i])
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(6, 1))
	SimHelpers.step_n(v, 5)
	assert_true(ship.cargo.is_empty())
	assert_true(v.get_state().crates[0].is_present())


func test_sailing_over_a_crate_collects_it() -> void:
	var v: Voyage = _voyage([Vector2i(4, 1)] as Array[Vector2i])
	v.get_state().ships[0].heading = 0.0
	v.submit(SimHelpers.sail(v, 1, 0, Vector2i(9, 1)))
	v.run_until_end()
	assert_eq(v.get_state().ships[0].cargo.size(), 1)


func test_full_hold_skips_the_crate() -> void:
	var v: Voyage = _voyage([Vector2i(5, 1)] as Array[Vector2i])
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(5, 1))
	ship.cargo = ["wood", "wood", "fish"] as Array[String]
	var events: Array[GameEvent] = SimHelpers.run_events(v, 10)
	assert_eq(ship.cargo.size(), 3)
	assert_true(v.get_state().crates[0].is_present())
	assert_eq(SimHelpers.of_type(events, CrateSystem.EVENT_CRATE_COLLECTED).size(), 0)


func test_crate_respawns_exactly_300_ticks_after_pickup() -> void:
	var v: Voyage = _voyage([Vector2i(5, 1)] as Array[Vector2i])
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(5, 1))
	v.step()  # tick 0: collected
	v.drain_events()
	ship.position = Vector2(0.5, 1.5)
	SimHelpers.step_n(v, 299)  # ticks 1..299
	assert_false(v.get_state().crates[0].is_present())
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1)  # tick 300
	assert_true(v.get_state().crates[0].is_present())
	var spawned: Array[GameEvent] = SimHelpers.of_type(events, CrateSystem.EVENT_CRATE_SPAWNED)
	assert_eq(spawned.size(), 1)
	assert_eq(spawned[0].tick, 300)
	assert_eq(spawned[0].data["kind"], v.get_state().crates[0].kind)


func test_crate_respawning_under_a_ship_is_collected_the_next_tick() -> void:
	var v: Voyage = _voyage([Vector2i(5, 1)] as Array[Vector2i])
	var ship: Ship = SimHelpers.put(v, 1, Vector2i(5, 1))
	v.step()
	ship.cargo.clear()
	SimHelpers.step_n(v, 299)  # ticks 1..299, ship stays on the point
	assert_true(ship.cargo.is_empty())
	v.step()  # tick 300: respawns, ship already ran its pickup this tick
	assert_true(v.get_state().crates[0].is_present())
	assert_true(ship.cargo.is_empty())
	v.step()  # tick 301
	assert_eq(ship.cargo.size(), 1)


func test_respawn_kinds_come_from_the_simulation_rng() -> void:
	var kinds: Array[String] = []
	for run: int in 2:
		var v: Voyage = _voyage([Vector2i(5, 1)] as Array[Vector2i])
		SimHelpers.put(v, 1, Vector2i(5, 1))
		v.step()
		SimHelpers.put(v, 1, Vector2i(0, 1))
		SimHelpers.step_n(v, 300)
		kinds.append(v.get_state().crates[0].kind)
	assert_eq(kinds[0], kinds[1])


func test_lower_captain_id_takes_a_contested_crate() -> void:
	var docks: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 2)]
	var v: Voyage = _voyage([Vector2i(5, 1)] as Array[Vector2i], docks, [SLOOP, SLOOP] as Array[int])
	var s1: Ship = SimHelpers.put(v, 1, Vector2i(5, 1))
	var s2: Ship = SimHelpers.put(v, 2, Vector2i(5, 1))
	v.step()
	assert_eq(s1.cargo.size(), 1)
	assert_true(s2.cargo.is_empty())


func test_contested_crate_goes_to_the_higher_id_when_the_lower_is_full() -> void:
	var docks: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 2)]
	var v: Voyage = _voyage([Vector2i(5, 1)] as Array[Vector2i], docks, [SLOOP, SLOOP] as Array[int])
	var s1: Ship = SimHelpers.put(v, 1, Vector2i(5, 1))
	var s2: Ship = SimHelpers.put(v, 2, Vector2i(5, 1))
	s1.cargo = ["wood", "wood", "wood"] as Array[String]
	v.step()
	assert_eq(s1.cargo.size(), 3)
	assert_eq(s2.cargo.size(), 1)
