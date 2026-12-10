extends GutTest
## Sudden treasure reveal (spec M4 T4).

const SLOOP: int = ShipClass.Kind.SLOOP


func _voyage(spots: Array[TreasureSite], start: int = 10) -> Voyage:
	var docks: Array[Vector2i] = [Vector2i(0, 10), Vector2i(59, 10), Vector2i(30, 20)]
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(60, 21), docks)
	m.treasure_spots = spots
	var v: Voyage = Voyage.create(m, 1, 60.0, [SLOOP, SLOOP, SLOOP] as Array[int],
		SimHelpers.reveal_event(start))
	return SimHelpers.quiet(v)


func _spots(xs: Array[int]) -> Array[TreasureSite]:
	var out: Array[TreasureSite] = []
	for i: int in xs.size():
		out.append(SimHelpers.treasure_site(i + 1, Vector2i(xs[i], 3), Vector2i(xs[i], 3)))
	return out


func _revealed(events: Array[GameEvent]) -> Array[GameEvent]:
	return SimHelpers.of_type(events, TreasureReveal.EVENT_TREASURE_REVEALED)


func test_each_captain_learns_their_own_nearest_spot() -> void:
	var v: Voyage = _voyage(_spots([3, 30, 56] as Array[int]))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 11)
	var s: VoyageState = v.get_state()
	assert_eq(s.get_captain(1).known_treasure, [1] as Array[int])
	assert_eq(s.get_captain(2).known_treasure, [3] as Array[int])
	assert_eq(s.get_captain(3).known_treasure, [2] as Array[int])
	var got: Array[GameEvent] = _revealed(events)
	assert_eq(got.size(), 3)
	for i: int in 3:
		assert_eq(got[i].data["captain_id"], i + 1)
		assert_eq(got[i].tick, 10)


func test_nothing_before_the_start_tick() -> void:
	var v: Voyage = _voyage(_spots([3] as Array[int]), 10)
	var events: Array[GameEvent] = SimHelpers.run_events(v, 10)
	assert_eq(_revealed(events).size(), 0)
	assert_eq(v.get_state().get_captain(1).known_treasure.size(), 0)


func test_none_if_all_spots_are_known() -> void:
	var v: Voyage = _voyage(_spots([3, 30] as Array[int]))
	for c: Captain in v.get_state().captains:
		c.known_treasure = [1, 2] as Array[int]
	var events: Array[GameEvent] = SimHelpers.run_events(v, 11)
	assert_eq(_revealed(events).size(), 0)
	assert_eq(SimHelpers.of_type(events, EventSystem.EVENT_STARTED).size(), 1)


func test_captain_with_something_to_learn_learns_it_while_another_knows_all() -> void:
	var v: Voyage = _voyage(_spots([3] as Array[int]))
	v.get_state().get_captain(2).known_treasure = [1] as Array[int]
	var got: Array[GameEvent] = _revealed(SimHelpers.run_events(v, 11))
	assert_eq(got.size(), 2)
	assert_eq(got[0].data["captain_id"], 1)
	assert_eq(got[1].data["captain_id"], 3)


func test_equal_distance_ties_go_to_the_lowest_spot_id() -> void:
	var spots: Array[TreasureSite] = [
		SimHelpers.treasure_site(1, Vector2i(5, 3), Vector2i(5, 3)),
		SimHelpers.treasure_site(2, Vector2i(5, 3), Vector2i(5, 3))]
	var v: Voyage = _voyage(spots)
	SimHelpers.run_events(v, 11)
	assert_eq(v.get_state().get_captain(1).known_treasure, [1] as Array[int])


func test_started_event_does_not_name_a_spot() -> void:
	var v: Voyage = _voyage(_spots([3] as Array[int]))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 11)
	var started: GameEvent = SimHelpers.of_type(events, EventSystem.EVENT_STARTED)[0]
	assert_eq(started.data["kind"], VoyageEvent.KIND_TREASURE_REVEAL)
	assert_eq(started.data["params"], {})
	assert_false(started.data.has("spot_id"))


func test_reveal_does_not_change_state_rng_and_is_deterministic() -> void:
	var a: Voyage = _voyage(_spots([3, 30] as Array[int]))
	var b: Voyage = _voyage(_spots([3, 30] as Array[int]), 5000)  # never starts
	SimHelpers.step_n(a, 20)
	SimHelpers.step_n(b, 20)
	assert_eq(a.get_state().rng.to_dict(), b.get_state().rng.to_dict())
	var c: Voyage = _voyage(_spots([3, 30] as Array[int]))
	SimHelpers.step_n(c, 20)
	assert_eq(StateHash.of(a.get_state().to_dict()), StateHash.of(c.get_state().to_dict()))
