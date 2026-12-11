extends GutTest
## EconomySimulation (tools/economy_simulation.gd, spec M5 T6): the harbour economy
## reaches full upgrade in 5 to 8 hours of play within 20 sessions.


func test_base_case_reaches_full_upgrade_in_5_to_8_hours() -> void:
	var res: Dictionary = EconomySimulation.run_player(100, 100, 20)
	assert_true(res["complete"], "all levels reached within 20 sessions")
	assert_true(EconomySimulation.variant_ok(res, 5.0, 8.0), "t_full %d s" % res["t_full"])


func test_simulation_is_deterministic() -> void:
	assert_eq(EconomySimulation.run_player(100, 100, 20), EconomySimulation.run_player(100, 100, 20))


func test_poor_rewards_do_not_complete_in_few_sessions() -> void:
	var res: Dictionary = EconomySimulation.run_player(20, 100, 5)
	assert_false(res["complete"])
	assert_eq(res["t_full"], -1)
	assert_false(EconomySimulation.variant_ok(res, 0.0, 99.0))


func test_variant_ok_checks_both_window_edges() -> void:
	var res: Dictionary = {"complete": true, "t_full": 5 * 3600}
	assert_true(EconomySimulation.variant_ok(res, 5.0, 8.0))
	res["t_full"] = 5 * 3600 - 1
	assert_false(EconomySimulation.variant_ok(res, 5.0, 8.0))
	res["t_full"] = 8 * 3600 + 1
	assert_false(EconomySimulation.variant_ok(res, 5.0, 8.0))


func test_all_variants_pass() -> void:
	var all: Dictionary = EconomySimulation.run_all()
	assert_true(all["ok"], all["text"])
