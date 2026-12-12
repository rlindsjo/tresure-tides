extends GutTest
## Simulation (tools/simulation.gd, spec M3 T12): arguments, record and summary maths.


func _rec(mode: float, rows: Array) -> Dictionary:
	var out: Array[Dictionary] = []
	for r: Array in rows:
		out.append({"slot": out.size(), "personality": r[0], "value": r[1], "place": 0,
			"banks": r[2], "max_fleet": r[3], "trade": r[4], "raid": r[5], "other": 0})
	return {"mode": mode, "map_seed": 1, "sim_seed": 1, "refused": 0, "captains": out}


func test_parse_defaults() -> void:
	var cfg: Dictionary = Simulation.parse_args(PackedStringArray())
	assert_eq(cfg["voyages"], 20)
	assert_eq(cfg["modes"], Simulation.MODES)
	assert_eq(cfg["difficulty"], "normal")


func test_parse_options() -> void:
	var cfg: Dictionary = Simulation.parse_args(PackedStringArray(["--voyages", "3",
		"--modes", "5,10", "--difficulty", "hard", "--seed", "7",
		"--personalities", "trader,bully,turtle,explorer"]))
	assert_eq(cfg["voyages"], 3)
	assert_eq(cfg["modes"], [300.0, 600.0] as Array[float])
	assert_eq(cfg["difficulty"], "hard")
	assert_eq(cfg["seed"], 7)
	assert_eq((cfg["personalities"] as Array).size(), 4)


func test_parse_errors() -> void:
	for args: Array in [["--voyages"], ["--voyages", "0"], ["--difficulty", "insane"],
			["--modes", "x"], ["--bogus", "1"], ["--personalities", "pirate"],
			["--personalities", "trader,bully"]]:
		assert_true(Simulation.parse_args(PackedStringArray(args)).has("error"), str(args))


func test_personality_rotation_covers_all_and_is_distinct_per_voyage() -> void:
	var seen: Dictionary = {}
	for index: int in Personality.NAMES.size():
		var p: Array[String] = Simulation.personalities_for(index, 4)
		assert_eq(p.size(), 4)
		var unique: Dictionary = {}
		for name: String in p:
			seen[name] = true
			unique[name] = true
		assert_eq(unique.size(), 4)
	assert_eq(seen.size(), Personality.NAMES.size())


func test_summary_win_rate_banks_and_last_share() -> void:
	var recs: Array[Dictionary] = [
		_rec(300.0, [["trader", 100, 4, 2, 60, 5], ["bully", 40, 2, 1, 0, 20]]),
		_rec(300.0, [["trader", 10, 6, 3, 10, 0], ["bully", 30, 4, 2, 0, 10]]),
	]
	var s: Dictionary = Simulation.summarize(recs)
	var m: Dictionary = s[300.0]
	assert_eq(m["voyages"], 2)
	var t: Dictionary = m["personalities"]["trader"]
	assert_almost_eq(t["win_rate"], 0.5, 0.0001)
	assert_almost_eq(t["avg_fleet"], 2.5, 0.0001)
	assert_eq(t["max_fleet"], 3)
	assert_almost_eq(t["banks_per_5min"], 5.0, 0.0001)
	assert_almost_eq(t["trade"], 35.0, 0.0001)
	assert_almost_eq(t["raid"], 2.5, 0.0001)
	assert_almost_eq(m["last_share"], (0.4 + 10.0 / 30.0) / 2.0, 0.0001)


func test_banks_are_scaled_to_five_minutes() -> void:
	var s: Dictionary = Simulation.summarize([_rec(900.0, [["trader", 5, 9, 1, 0, 0]])])
	assert_almost_eq(s[900.0]["personalities"]["trader"]["banks_per_5min"], 3.0, 0.0001)


func test_ties_share_the_win() -> void:
	var s: Dictionary = Simulation.summarize([_rec(300.0, [["trader", 5, 1, 1, 0, 0],
			["bully", 5, 1, 1, 0, 0]])])
	assert_almost_eq(s[300.0]["personalities"]["bully"]["win_rate"], 0.5, 0.0001)


func test_report_ends_with_win_rates_pooled_over_modes() -> void:
	# trader: 1 win of 1 slot at 5 min, 0 of 3 at 10 min: pooled 25%, mean of rates 50%.
	var recs: Array[Dictionary] = [
		_rec(300.0, [["trader", 9, 0, 1, 0, 0], ["bully", 1, 0, 1, 0, 0]]),
	]
	for i: int in 3:
		recs.append(_rec(600.0, [["trader", 1, 0, 1, 0, 0], ["bully", 9, 0, 1, 0, 0]]))
	var text: String = Simulation.format(Simulation.summarize(recs), "normal")
	assert_eq(text.split("\n")[-1], "win rate all modes: bully 75.0%, trader 25.0%")


func test_failed_records_are_skipped() -> void:
	assert_true(Simulation.summarize([{}] as Array[Dictionary]).is_empty())


func test_run_voyage_record_is_deterministic_and_consistent() -> void:
	var pers: Array[String] = ["trader", "bully", "turtle", "explorer"]
	var a: Dictionary = Simulation.run_voyage(85, 5, 60.0, pers, "normal")
	var b: Dictionary = Simulation.run_voyage(85, 5, 60.0, pers, "normal")
	assert_eq(a, b)
	assert_eq(a["captains"].size(), 4)
	assert_eq(a["refused"], 0)
	for row: Dictionary in a["captains"]:
		assert_true(row["max_fleet"] >= 1)
		assert_true(row["place"] >= 1)
		assert_true(row["trade"] >= 0 and row["raid"] >= 0)


func test_run_produces_report() -> void:
	var cfg: Dictionary = Simulation.parse_args(PackedStringArray(["--voyages", "1",
		"--modes", "1"]))
	var text: String = Simulation.run(cfg)
	assert_string_contains(text, "== 1 min, 1 voyages")
	assert_string_contains(text, "banks/5min")
	assert_string_contains(text, "last place banks")
