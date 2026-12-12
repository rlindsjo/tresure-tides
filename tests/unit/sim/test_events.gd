extends GutTest
## Event framework and planner (spec M4 T4): at most one event, serialisable, deterministic.

const SLOOP: int = ShipClass.Kind.SLOOP
const W: int = 50
const H: int = 24


func _docks() -> Array[Vector2i]:
	return [Vector2i(0, 0), Vector2i(W - 1, H - 1)] as Array[Vector2i]


func _map() -> SeaMap:
	return SimHelpers.map(SimHelpers.empty_sea(W, H), _docks())


func _voyage(event: VoyageEvent, seed_value: int = 1, seconds: float = 60.0) -> Voyage:
	var v: Voyage = Voyage.create(_map(), seed_value, seconds, [SLOOP, SLOOP] as Array[int], event)
	return SimHelpers.quiet(v)


func _hash(v: Voyage) -> String:
	return StateHash.of(v.get_state().to_dict())


# --- planning ---

func test_plan_over_2000_seeds_has_about_eight_ninths_events_in_range() -> void:
	var map: SeaMap = _map()
	var duration: int = 1200
	var lo: int = floori(SimConstants.EVENT_MIN_FRACTION * duration)
	var hi: int = floori(SimConstants.EVENT_MAX_FRACTION * duration)
	var none: int = 0
	var kinds: Dictionary = {}
	for seed_value: int in 2000:
		var e: VoyageEvent = EventPlanner.plan(map, seed_value, duration)
		if e == null:
			none += 1
			continue
		kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
		assert_between(e.start_tick, lo, hi)
		assert_eq(e.phase, VoyageEvent.PHASE_PLANNED)
		assert_gt(e.end_tick, e.start_tick)
		assert_between(e.seed, 0, 2147483646)
		if e.kind == VoyageEvent.KIND_FOG_BANK:
			var centre: Vector2 = FogBank.centre_of(e)
			for dock: Vector2i in map.home_docks:
				assert_gte(centre.distance_to(Vector2(dock) + Vector2(0.5, 0.5)),
					SimConstants.EVENT_DOCK_CLEAR_TILES)
	assert_between(float(none) / 2000.0, 0.08, 0.15)  # about 1/9
	assert_eq(kinds.size(), 4, "all four kinds are planned")
	for kind: String in EventPlanner.KINDS:
		assert_between(int(kinds[kind]), 350, 520)  # about 2/9 of 2000 = 444 each


func test_same_seed_plans_the_same_event() -> void:
	for seed_value: int in 50:
		var a: VoyageEvent = EventPlanner.plan(_map(), seed_value, 1200)
		var b: VoyageEvent = EventPlanner.plan(_map(), seed_value, 1200)
		assert_eq(a.to_dict() if a != null else null, b.to_dict() if b != null else null)


func _seed_with(kind: String) -> int:
	for seed_value: int in 200:
		var e: VoyageEvent = EventPlanner.plan(_map(), seed_value, 1200)
		if e != null and e.kind == kind:
			return seed_value
	return -1


func _seed_without_event() -> int:
	for seed_value: int in 200:
		if EventPlanner.plan(_map(), seed_value, 1200) == null:
			return seed_value
	return -1


func test_create_stores_the_plan_and_the_override_wins() -> void:
	var seed_value: int = _seed_with(VoyageEvent.KIND_FOG_BANK)
	assert_gte(seed_value, 0)
	var planned: Voyage = _voyage(null, seed_value)
	assert_eq(planned.get_state().event.to_dict(),
		EventPlanner.plan(_map(), seed_value, 1200).to_dict())
	var forced: VoyageEvent = SimHelpers.reveal_event(300)
	var v: Voyage = _voyage(forced, seed_value)
	assert_eq(v.get_state().event, forced)
	assert_eq(v.get_state().event.phase, VoyageEvent.PHASE_PLANNED)


func test_a_seed_without_event_creates_a_voyage_without_one() -> void:
	var seed_value: int = _seed_without_event()
	assert_gte(seed_value, 0)
	assert_null(_voyage(null, seed_value).get_state().event)


func test_planning_never_touches_the_state_rng() -> void:
	var seed_value: int = _seed_with(VoyageEvent.KIND_FOG_BANK)
	var with_plan: Voyage = _voyage(null, seed_value)
	var other: Voyage = _voyage(SimHelpers.reveal_event(900), seed_value)
	var without: Voyage = _voyage(null, seed_value)
	without.get_state().event = null
	assert_eq(with_plan.get_state().rng.to_dict(), without.get_state().rng.to_dict())
	assert_eq(other.get_state().rng.to_dict(), without.get_state().rng.to_dict())


# --- none and one event at voyage level ---

func test_voyage_without_event_runs_and_emits_no_event_events() -> void:
	var v: Voyage = _voyage(null, _seed_without_event())
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1200)
	assert_eq(SimHelpers.of_type(events, EventSystem.EVENT_STARTED).size(), 0)
	assert_eq(SimHelpers.of_type(events, EventSystem.EVENT_ENDED).size(), 0)
	assert_true(v.get_state().ended)


func test_voyage_with_one_event_ends_with_it_done_and_one_start_and_end() -> void:
	for event: VoyageEvent in [SimHelpers.fog_event(Vector2i(25, 12), 300),
			SimHelpers.reveal_event(300)]:
		var v: Voyage = _voyage(event)
		var events: Array[GameEvent] = SimHelpers.run_events(v, 1200)
		assert_eq(SimHelpers.of_type(events, EventSystem.EVENT_STARTED).size(), 1)
		assert_eq(SimHelpers.of_type(events, EventSystem.EVENT_ENDED).size(), 1)
		assert_eq(v.get_state().event.phase, VoyageEvent.PHASE_DONE)
		assert_true(v.get_state().ended)


func test_voyage_ending_before_the_event_ends_leaves_it_active_without_event_ended() -> void:
	var v: Voyage = _voyage(SimHelpers.fog_event(Vector2i(25, 12), 1000))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 1200)
	assert_eq(v.get_state().event.phase, VoyageEvent.PHASE_ACTIVE)
	assert_eq(SimHelpers.of_type(events, EventSystem.EVENT_ENDED).size(), 0)


func test_event_starts_exactly_on_start_tick_and_ends_on_end_tick_minus_one() -> void:
	var v: Voyage = _voyage(SimHelpers.fog_event(Vector2i(25, 12), 300))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 300)  # ticks 0 to 299
	assert_eq(SimHelpers.of_type(events, EventSystem.EVENT_STARTED).size(), 0)
	assert_eq(v.get_state().event.phase, VoyageEvent.PHASE_PLANNED)
	events = SimHelpers.run_events(v, 1)  # tick 300
	var started: Array[GameEvent] = SimHelpers.of_type(events, EventSystem.EVENT_STARTED)
	assert_eq(started.size(), 1)
	assert_eq(started[0].tick, 300)
	assert_eq(started[0].data["kind"], VoyageEvent.KIND_FOG_BANK)
	assert_eq(started[0].data["end_tick"], 900)
	assert_eq(v.get_state().event.phase, VoyageEvent.PHASE_ACTIVE)
	events = SimHelpers.run_events(v, 598)  # ticks 301 to 898
	assert_eq(SimHelpers.of_type(events, EventSystem.EVENT_ENDED).size(), 0)
	events = SimHelpers.run_events(v, 1)  # tick 899
	var ended: Array[GameEvent] = SimHelpers.of_type(events, EventSystem.EVENT_ENDED)
	assert_eq(ended.size(), 1)
	assert_eq(ended[0].tick, 899)
	assert_eq(v.get_state().event.phase, VoyageEvent.PHASE_DONE)


func test_instant_reveal_ends_on_its_start_tick() -> void:
	var v: Voyage = _voyage(SimHelpers.reveal_event(300))
	var events: Array[GameEvent] = SimHelpers.run_events(v, 301)
	var started: Array[GameEvent] = SimHelpers.of_type(events, EventSystem.EVENT_STARTED)
	var ended: Array[GameEvent] = SimHelpers.of_type(events, EventSystem.EVENT_ENDED)
	assert_eq(started.size(), 1)
	assert_eq(ended.size(), 1)
	assert_eq(started[0].tick, 300)
	assert_eq(ended[0].tick, 300)
	assert_eq(v.get_state().event.phase, VoyageEvent.PHASE_DONE)


func test_done_event_does_nothing_more() -> void:
	var v: Voyage = _voyage(SimHelpers.reveal_event(10))
	SimHelpers.step_n(v, 20)
	v.drain_events()
	var events: Array[GameEvent] = []
	EventSystem.run(v.get_state(), events)
	assert_eq(events.size(), 0)


# --- serialisation ---

func _roundtrip(v: Voyage) -> VoyageState:
	var parsed: Variant = JSON.parse_string(JSON.stringify(v.get_state().to_dict(), "", true, true))
	return VoyageState.from_dict(parsed)


func test_json_round_trip_keeps_the_state_hash_in_every_phase() -> void:
	for event: VoyageEvent in [SimHelpers.fog_event(Vector2i(25, 12), 100),
			SimHelpers.reveal_event(100)]:
		var v: Voyage = _voyage(event)
		for at: int in [50, 100, 300, 700]:  # planned, planned (start_tick not run yet), active or done, done
			SimHelpers.step_n(v, at - v.get_state().tick)
			var back: VoyageState = _roundtrip(v)
			assert_not_null(back, "tick %d" % at)
			assert_eq(StateHash.of(back.to_dict()), _hash(v), "tick %d" % at)


func test_round_trip_then_resume_matches_the_uninterrupted_run() -> void:
	var a: Voyage = _voyage(SimHelpers.fog_event(Vector2i(25, 12), 100))
	var b: Voyage = _voyage(SimHelpers.fog_event(Vector2i(25, 12), 100))
	SimHelpers.step_n(a, 400)
	SimHelpers.step_n(b, 400)
	var resumed: Voyage = Voyage.from_state(_roundtrip(b))
	a.run_until_end()
	resumed.run_until_end()
	assert_eq(_hash(resumed), _hash(a))


func test_null_event_round_trips() -> void:
	var v: Voyage = _voyage(null, _seed_without_event())
	assert_null(v.get_state().to_dict()["event"])
	assert_null(_roundtrip(v).event)


func test_from_dict_rejects_a_dict_without_event() -> void:
	var d: Dictionary = _voyage(SimHelpers.reveal_event(100)).get_state().to_dict()
	d.erase("event")
	assert_null(VoyageState.from_dict(d))


func test_from_dict_rejects_bad_events() -> void:
	var good: Dictionary = _voyage(SimHelpers.fog_event(Vector2i(25, 12), 100)).get_state().to_dict()
	var mutations: Array[Callable] = [
		func(e: Dictionary) -> void: e["kind"] = "kraken",
		func(e: Dictionary) -> void: e["phase"] = "later",
		func(e: Dictionary) -> void: e["end_tick"] = e["start_tick"],
		func(e: Dictionary) -> void: e["end_tick"] = e["start_tick"] + 5,
		func(e: Dictionary) -> void: e["start_tick"] = 5000; e["end_tick"] = 5600,
		func(e: Dictionary) -> void: e["params"]["radius"] = 3.0,
		func(e: Dictionary) -> void: e["params"]["cell"] = [999, 3],
		func(e: Dictionary) -> void: e["params"] = {},
		func(e: Dictionary) -> void: e["phase"] = "done",
		func(e: Dictionary) -> void: e["seed"] = -1,
	]
	for i: int in mutations.size():
		var d: Dictionary = good.duplicate(true)
		mutations[i].call(d["event"])
		assert_null(VoyageState.from_dict(d), "mutation %d" % i)
	assert_not_null(VoyageState.from_dict(good.duplicate(true)))


# --- determinism ---

func test_same_seed_gives_the_same_final_hash() -> void:
	var a: Voyage = _voyage(null, 5)
	var b: Voyage = _voyage(null, 5)
	a.run_until_end()
	b.run_until_end()
	assert_eq(_hash(a), _hash(b))
