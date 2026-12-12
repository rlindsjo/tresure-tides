extends GutTest


func test_banner_text_per_event_kind() -> void:
	assert_eq(EventLook.banner_text(VoyageEvent.KIND_FOG_BANK), "Fog bank!")
	assert_eq(EventLook.banner_text(VoyageEvent.KIND_TREASURE_REVEAL), "Treasure revealed!")
	assert_eq(EventLook.banner_text(VoyageEvent.KIND_TAILWIND), "Tailwind!")
	assert_eq(EventLook.banner_text(VoyageEvent.KIND_SERPENT), "Sea serpent!")
	assert_eq(EventLook.banner_text("nonsense"), "")


func test_banner_comes_from_the_started_event_only() -> void:
	var ended: Array[GameEvent] = [GameEvent.make(EventSystem.EVENT_ENDED, 5,
		{"kind": VoyageEvent.KIND_FOG_BANK})]
	assert_eq(EventLook.banner_for(ended), "")
	var started: Array[GameEvent] = [GameEvent.make(EventSystem.EVENT_STARTED, 5,
		{"kind": VoyageEvent.KIND_SERPENT})]
	assert_eq(EventLook.banner_for(started), "Sea serpent!")


func test_glint_only_for_leaders() -> void:
	var state := VoyageState.new()
	state.leaders = [2]
	assert_true(EventLook.glints(state, 2))
	assert_false(EventLook.glints(state, 1))


func test_glint_pulse_stays_in_range_and_loops() -> void:
	for t: int in 100:
		assert_between(EventLook.glint_pulse(float(t)), 0.0, 1.0)
	assert_almost_eq(EventLook.glint_pulse(0.0),
		EventLook.glint_pulse(EventLook.GLINT_PERIOD_TICKS), 0.0001)


func test_streaks_move_and_wrap_inside_the_lane() -> void:
	var a: Array[float] = EventLook.streak_fractions(0.0)
	var b: Array[float] = EventLook.streak_fractions(10.0)
	assert_eq(a.size(), EventLook.STREAK_COUNT)
	assert_ne(a, b)
	for f: float in b:
		assert_between(f, 0.0, 1.0)
	assert_almost_eq(a[0], EventLook.streak_fractions(EventLook.STREAK_PERIOD_TICKS)[0], 0.0001)


func test_bottle_bob_is_small() -> void:
	for t: int in 50:
		assert_lt(absf(EventLook.bottle_bob(float(t), 3)), 0.1)
