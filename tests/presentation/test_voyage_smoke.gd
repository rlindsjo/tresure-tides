extends GutTest
## Presentation must not change the simulation: the whole recorded replay is
## played through the real node tree (runner, view, HUD) one tick at a time.

const REPLAY_PATH: String = "res://tests/replays/m1_generated_map.json"


func _replay() -> Replay:
	return ReplayCapture.load_replay(REPLAY_PATH)


func test_full_replay_through_the_view_matches_the_expected_hash_and_results() -> void:
	var replay: Replay = _replay()
	assert_not_null(replay)
	var voyage: Voyage = Voyage.create(replay.build_map(), replay.sim_seed,
			replay.duration_seconds, replay.ship_classes)
	var scene := VoyageScene.new()
	add_child_autofree(scene)
	scene.setup(voyage, ReplayCommandSource.new(replay))
	var ended: Array[VoyageResult] = []
	scene.runner.ended.connect(func(r: VoyageResult) -> void: ended.append(r))
	var steps: int = 0
	while not voyage.get_state().ended and steps < 100_000:
		scene.runner.step_once()
		steps += 1
	var state: VoyageState = voyage.get_state()
	assert_true(state.ended)
	assert_eq(StateHash.of(state.to_dict()), replay.expected_hash)
	assert_eq(scene.runner.refused_source_commands, 0)
	assert_eq(ended.size(), 1, "ended is emitted once")
	var result: VoyageResult = VoyageResult.from_state(state)
	assert_eq(ended[0].to_dict(), result.to_dict())
	for expected: Dictionary in replay.expected_results:
		var row: Dictionary = result.row_for(expected["captain_id"])
		assert_eq(row["value"], expected["value"])
		assert_eq(row["place"], expected["place"])
	await get_tree().process_frame  # lets the HUD's queued row frees run


func test_hud_shows_zero_time_and_the_ranking_matches_the_places_at_the_end() -> void:
	var replay: Replay = _replay()
	var voyage: Voyage = Voyage.create(replay.build_map(), replay.sim_seed,
			replay.duration_seconds, replay.ship_classes)
	var scene := VoyageScene.new()
	add_child_autofree(scene)
	scene.setup(voyage, ReplayCommandSource.new(replay))
	while not voyage.get_state().ended:
		scene.runner.step_once()
	assert_eq(scene.hud._timer_label.text, "0:00")
	var rows: Array[Dictionary] = RankingRows.rows(voyage.get_state())
	var result: VoyageResult = VoyageResult.from_state(voyage.get_state())
	assert_eq(rows.size(), result.rows.size())
	for row: Dictionary in rows:
		assert_eq(row["place"], result.row_for(row["captain_id"])["place"])
	assert_eq(scene.hud._ranking_shown, rows)
	await get_tree().process_frame
