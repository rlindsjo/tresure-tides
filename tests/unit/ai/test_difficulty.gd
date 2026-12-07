extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP
const SEED: int = 11
const SHIP_ID: int = 100


## One captain with one stopped ship at (0,1) on a 30x3 sea, two crates:
## far (id 1 at 10,1) and near (id 2 at 2,1, not yet present).
func _setup(level: String) -> Dictionary:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(30, 3),
			[Vector2i(0, 1)] as Array[Vector2i])
	var v: Voyage = SimHelpers.quiet(Voyage.create(m, SEED, 120.0, [SLOOP] as Array[int]))
	var s: VoyageState = v.get_state()
	var ai := AICaptain.new(s.captains[0].id, s.captains[0].slot, SEED, AiPath.new(m))
	ai.set_difficulty(level)
	var obs: Observation = Observation.build(s, s.captains[0].id)
	obs.tick = obs.tick - obs.tick % AICaptain.DECISION_TICKS + obs.slot % AICaptain.DECISION_TICKS
	obs.own_ships[0]["id"] = SHIP_ID
	obs.own_ships[0]["stopped"] = true
	obs.crates.append(_crate(1, Vector2i(10, 1)))
	return {"ai": ai, "obs": obs, "state": s}


func _crate(id: int, cell: Vector2i) -> Dictionary:
	return {"id": id, "tile": cell, "landing": cell, "kind": "fish", "present": true}


## The cell of the first SailTo command, or (-1,-1).
func _sail_cell(cmds: Array[Command]) -> Vector2i:
	for c: Command in cmds:
		if c is SailToCommand:
			return (c as SailToCommand).target
	return Vector2i(-1, -1)


func test_table_values() -> void:
	var e: Dictionary = Difficulty.by_name("easy")
	var n: Dictionary = Difficulty.by_name("normal")
	var h: Dictionary = Difficulty.by_name("hard")
	assert_eq([e["reaction_ticks"], n["reaction_ticks"], h["reaction_ticks"]], [20, 10, 4])
	assert_eq([e["aim_error"], n["aim_error"], h["aim_error"]], [1.2, 0.6, 0.2])
	assert_eq([e["second_best"], n["second_best"], h["second_best"]], [0.25, 0.10, 0.03])
	assert_eq(Difficulty.by_name("")["reaction_ticks"], 0)
	assert_true(Difficulty.is_valid("hard"))
	assert_false(Difficulty.is_valid("brutal"))
	assert_eq(Difficulty.NAMES.size(), 3)


func test_no_level_changes_the_order_at_once() -> void:
	var d: Dictionary = _setup("")
	var ai: AICaptain = d["ai"]
	var obs: Observation = d["obs"]
	assert_eq(_sail_cell(ai.think(obs.tick, obs)), Vector2i(10, 1))
	obs.crates.append(_crate(2, Vector2i(2, 1)))
	obs.tick += AICaptain.DECISION_TICKS
	assert_eq(_sail_cell(ai.think(obs.tick, obs)), Vector2i(2, 1))


func test_reaction_delay_acts_at_the_delay_not_before() -> void:
	# Easy: 20 ticks. The better crate shows up at t0; the order changes at t0+20.
	var d: Dictionary = _setup("easy")
	var ai: AICaptain = d["ai"]
	var obs: Observation = d["obs"]
	assert_eq(_sail_cell(ai.think(obs.tick, obs)), Vector2i(10, 1))
	obs.crates.append(_crate(2, Vector2i(2, 1)))
	obs.tick += 10
	assert_eq(_sail_cell(ai.think(obs.tick, obs)), Vector2i(10, 1), "t0: still the old order")
	obs.tick += 10
	assert_eq(_sail_cell(ai.think(obs.tick, obs)), Vector2i(10, 1), "t0+10: still waiting")
	obs.tick += 10
	assert_eq(_sail_cell(ai.think(obs.tick, obs)), Vector2i(2, 1), "t0+20: acts")


func test_normal_acts_one_decision_after_the_change() -> void:
	var d: Dictionary = _setup("normal")
	var ai: AICaptain = d["ai"]
	var obs: Observation = d["obs"]
	ai.think(obs.tick, obs)
	obs.crates.append(_crate(2, Vector2i(2, 1)))
	obs.tick += 10
	assert_eq(_sail_cell(ai.think(obs.tick, obs)), Vector2i(10, 1))
	obs.tick += 10
	assert_eq(_sail_cell(ai.think(obs.tick, obs)), Vector2i(2, 1))


func test_the_delay_restarts_when_the_best_option_changes() -> void:
	var d: Dictionary = _setup("easy")
	var ai: AICaptain = d["ai"]
	var obs: Observation = d["obs"]
	ai.think(obs.tick, obs)
	obs.crates.append(_crate(2, Vector2i(2, 1)))
	obs.tick += 10
	ai.think(obs.tick, obs)  # crate 2 starts waiting
	# A still better crate (3, adjacent) appears and crate 2 is gone: restart.
	obs.crates.remove_at(1)
	obs.crates.append(_crate(3, Vector2i(1, 1)))
	obs.tick += 10
	assert_eq(_sail_cell(ai.think(obs.tick, obs)), Vector2i(10, 1))
	obs.tick += 10
	assert_eq(_sail_cell(ai.think(obs.tick, obs)), Vector2i(10, 1), "only 10 ticks since crate 3")
	obs.tick += 10
	assert_eq(_sail_cell(ai.think(obs.tick, obs)), Vector2i(1, 1))


func test_a_vanished_target_is_dropped_without_waiting() -> void:
	var d: Dictionary = _setup("easy")
	var ai: AICaptain = d["ai"]
	var obs: Observation = d["obs"]
	ai.think(obs.tick, obs)
	obs.crates.clear()
	obs.crates.append(_crate(2, Vector2i(2, 1)))
	obs.tick += 10
	assert_eq(_sail_cell(ai.think(obs.tick, obs)), Vector2i(2, 1))


func test_aim_offset_is_bounded_and_seeded() -> void:
	for level: String in Difficulty.NAMES:
		var a := AICaptain.new(7, 0, SEED, null)
		var b := AICaptain.new(7, 0, SEED, null)
		a.set_difficulty(level)
		b.set_difficulty(level)
		var limit: float = Difficulty.by_name(level)["aim_error"]
		for i: int in 50:
			var oa: Vector2 = a._target(i, 1, "ship", 2).aim_offset
			var ob: Vector2 = b._target(i, 1, "ship", 2).aim_offset
			assert_eq(oa, ob, "same seed, same offsets")
			assert_lte(oa.length(), limit + 1e-6)


func test_no_level_sends_zero_aim_offset_and_draws_nothing() -> void:
	var a := AICaptain.new(7, 0, SEED, null)
	var before: int = a.rng.get_state()
	assert_eq(a._target(0, 1, "ship", 2).aim_offset, Vector2.ZERO)
	assert_eq(a.rng.get_state(), before)


func test_hard_aims_better_than_easy_on_average() -> void:
	var means: Dictionary = {}
	for level: String in ["easy", "hard"]:
		var a := AICaptain.new(7, 0, SEED, null)
		a.set_difficulty(level)
		var sum: float = 0.0
		for i: int in 200:
			sum += a._target(i, 1, "ship", 2).aim_offset.length()
		means[level] = sum / 200.0
	assert_lt(means["hard"], means["easy"])
	assert_gt(means["easy"], 0.5, "easy is about 2/3 of 1.2")
	assert_lt(means["hard"], 0.2)


## Second best: with an invalid held order, every decision is a fresh choice.
func _second_best_count(level: String, draws: int) -> int:
	var d: Dictionary = _setup(level)
	var ai: AICaptain = d["ai"]
	var obs: Observation = d["obs"]
	obs.crates.append(_crate(2, Vector2i(2, 1)))  # best; crate 1 is second
	var second: int = 0
	for i: int in draws:
		ai._options[SHIP_ID] = AiOption.make(AiOption.Kind.CRATE, Vector2i(29, 2), 999, SHIP_ID)
		if _sail_cell(ai.think(obs.tick, obs)) == Vector2i(10, 1):
			second += 1
	return second


func test_second_best_frequency_within_tolerance() -> void:
	assert_between(_second_best_count("easy", 1000), 200, 300)
	assert_between(_second_best_count("normal", 1000), 60, 140)
	assert_between(_second_best_count("hard", 1000), 10, 55)
	assert_eq(_second_best_count("", 200), 0)


func test_second_best_is_repeatable() -> void:
	assert_eq(_second_best_count("normal", 300), _second_best_count("normal", 300))


func test_ai_draws_never_touch_the_sim_rng() -> void:
	var d: Dictionary = _setup("easy")
	var s: VoyageState = d["state"]
	var ai: AICaptain = d["ai"]
	var obs: Observation = d["obs"]
	var hash_before: int = s.rng.get_state()
	assert_ne(ai.rng, s.rng)
	for i: int in 50:
		ai._options[SHIP_ID] = AiOption.make(AiOption.Kind.CRATE, Vector2i(29, 2), 999, SHIP_ID)
		ai.think(obs.tick, obs)
		ai._target(i, 1, "ship", 2)
	assert_eq(s.rng.get_state(), hash_before)


func test_difficulty_never_changes_ship_speed() -> void:
	# Data holds no speed field and the observation speed is the class's.
	for level: String in Difficulty.NAMES:
		assert_false(Difficulty.by_name(level).has("speed"))
