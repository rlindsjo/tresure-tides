extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP

var _runner: VoyageRunner
var _tick_events: int = 0
var _ended_count: int = 0


func _voyage(seconds: float = 60.0) -> Voyage:
	var rows: Array[String] = SimHelpers.empty_sea(12, 3)
	return SimHelpers.voyage(rows, [Vector2i(0, 1)] as Array[Vector2i],
		[SLOOP] as Array[int], seconds)


func _runner_for(v: Voyage, src: CommandSource = null) -> VoyageRunner:
	_runner = VoyageRunner.new()
	add_child_autofree(_runner)
	_runner.setup(v, src)
	return _runner


func _frames(r: VoyageRunner, n: int, delta: float = 0.05) -> void:
	for i: int in n:
		r._process(delta)


func _tick(r: VoyageRunner) -> int:
	return r.voyage.get_state().tick


func test_speed_1_runs_one_tick_per_frame() -> void:
	var r: VoyageRunner = _runner_for(_voyage())
	_frames(r, 100)
	assert_eq(_tick(r), 100)


func test_speed_4_runs_four_ticks_per_frame() -> void:
	var r: VoyageRunner = _runner_for(_voyage(60.0))
	r.speed = 4.0
	_frames(r, 100)
	assert_eq(_tick(r), 400)


func test_speed_half_runs_one_tick_every_two_frames() -> void:
	var r: VoyageRunner = _runner_for(_voyage())
	r.speed = 0.5
	_frames(r, 100)
	assert_eq(_tick(r), 50)


func test_odd_frame_times_lose_no_ticks() -> void:
	var r: VoyageRunner = _runner_for(_voyage())
	_frames(r, 200, 0.01)  # two seconds in total
	assert_eq(_tick(r), 40)


func test_steps_per_frame_are_capped_and_excess_dropped() -> void:
	var r: VoyageRunner = _runner_for(_voyage())
	r._process(10.0)
	assert_eq(_tick(r), VoyageRunner.MAX_STEPS_PER_FRAME)
	assert_lt(r.alpha(), 1.0)
	r._process(0.0)
	assert_eq(_tick(r), VoyageRunner.MAX_STEPS_PER_FRAME)


func test_paused_runner_does_not_tick_and_step_once_still_does() -> void:
	var r: VoyageRunner = _runner_for(_voyage())
	r.paused = true
	_frames(r, 10)
	assert_eq(_tick(r), 0)
	r.step_once()
	assert_eq(_tick(r), 1)


func test_replay_source_submits_commands_on_their_tick() -> void:
	var v: Voyage = _voyage()
	var cid: int = v.get_state().captains[0].id
	var cmds: Array[Command] = [SimHelpers.sail(v, cid, 3, Vector2i(10, 1))]
	var replay: Replay = Replay.new()
	replay.commands = cmds
	var r: VoyageRunner = _runner_for(v, ReplayCommandSource.new(replay))
	var ship: Ship = v.get_state().first_ship_of(cid)
	for i: int in 3:
		r.step_once()
	assert_eq(ship.position, Vector2(0.5, 1.5), "nothing before tick 3")
	assert_eq(ship.order_kind, Ship.OrderKind.NONE)
	r.step_once()
	assert_ne(ship.order_kind, Ship.OrderKind.NONE, "order applied on tick 3")


func test_replay_source_keeps_file_order_within_a_tick() -> void:
	var replay: Replay = Replay.new()
	replay.commands = [SimHelpers.sail(_voyage(), 1, 2, Vector2i(1, 1)),
		SimHelpers.sail(_voyage(), 1, 5, Vector2i(2, 1)),
		SimHelpers.sail(_voyage(), 1, 2, Vector2i(3, 1))] as Array[Command]
	var src := ReplayCommandSource.new(replay)
	var at2: Array[Command] = src.commands_for_tick(2)
	assert_eq(at2.size(), 2)
	assert_eq((at2[0] as SailToCommand).target, Vector2i(1, 1))
	assert_eq((at2[1] as SailToCommand).target, Vector2i(3, 1))
	assert_eq(src.commands_for_tick(3).size(), 0)


func test_replay_runner_rejects_player_commands() -> void:
	var v0: Voyage = _voyage()
	var r: VoyageRunner = _runner_for(v0, ReplayCommandSource.new(Replay.new()))
	assert_false(r.submit_player(SimHelpers.sail(v0, 0, 0, Vector2i(5, 1))))


func test_player_commands_are_stamped_with_player_and_next_tick() -> void:
	var v: Voyage = _voyage()
	var r: VoyageRunner = _runner_for(v)
	_frames(r, 4)
	var cmd: SailToCommand = SimHelpers.sail(v, 1, 0, Vector2i(10, 1))
	cmd.captain_id = 999
	assert_true(r.submit_player(cmd))
	assert_eq(cmd.captain_id, r.player_captain_id)
	assert_eq(cmd.captain_id, v.get_state().captain_for_slot(0).id)
	assert_eq(cmd.tick, 4)
	r.step_once()
	assert_ne(v.get_state().first_ship_of(r.player_captain_id).order_kind, Ship.OrderKind.NONE)


func test_smoothing_is_previous_at_alpha_0_and_current_at_alpha_1() -> void:
	var v: Voyage = _voyage()
	var r: VoyageRunner = _runner_for(v)
	var cid: int = r.player_captain_id
	var sid: int = r.selection.selected_id
	var start: Vector2 = v.get_state().first_ship_of(cid).position
	assert_eq(r.smoothed_position(sid), start, "before the first step")
	r.submit_player(SimHelpers.sail(v, cid, 0, Vector2i(10, 1)))
	r.step_once()
	var now: Vector2 = v.get_state().first_ship_of(cid).position
	assert_ne(now, start)
	assert_eq(r.alpha(), 0.0)
	assert_eq(r.smoothed_position(sid), start)
	r._process(0.025)
	assert_almost_eq(r.alpha(), 0.5, 0.0001)
	assert_almost_eq(r.smoothed_position(sid).x, (start.x + now.x) / 2.0, 0.0001)
	r._process(0.025)  # a full tick later the next step has run, so check the step itself
	assert_eq(_tick(r), 2)


func _on_ticked(_events: Array[GameEvent]) -> void:
	_tick_events += 1


func _on_ended(_result: VoyageResult) -> void:
	_ended_count += 1


func test_ended_is_emitted_once_and_ticking_stops() -> void:
	_tick_events = 0
	_ended_count = 0
	var r: VoyageRunner = _runner_for(_voyage(1.0))  # 20 ticks
	r.ticked.connect(_on_ticked)
	r.ended.connect(_on_ended)
	_frames(r, 40)
	r.step_once()
	assert_eq(_ended_count, 1)
	assert_eq(_tick_events, 20)
	assert_eq(_tick(r), 20)


func test_one_sixtieth_frames_give_exactly_200_ticks_in_600_frames() -> void:
	var r: VoyageRunner = _runner_for(_voyage(60.0))
	_frames(r, 600, 1.0 / 60.0)
	assert_eq(_tick(r), 200)


func test_negative_delta_adds_nothing_and_alpha_stays_in_range() -> void:
	var r: VoyageRunner = _runner_for(_voyage())
	r._process(0.025)
	r._process(-1.0)
	assert_almost_eq(r.alpha(), 0.5, 0.0001)
	r.speed = -2.0
	r._process(0.05)
	assert_almost_eq(r.alpha(), 0.5, 0.0001)
	assert_eq(_tick(r), 0)


func test_huge_delta_is_capped_and_alpha_stays_in_range() -> void:
	var r: VoyageRunner = _runner_for(_voyage())
	r._process(1.0e12)
	assert_eq(_tick(r), VoyageRunner.MAX_STEPS_PER_FRAME)
	assert_between(r.alpha(), 0.0, 1.0)
	r.speed = 1.0e9
	r._process(1.0e9)
	assert_between(r.alpha(), 0.0, 1.0)


func test_smoothed_values_equal_final_state_after_the_end() -> void:
	var v: Voyage = _voyage(1.0)
	var r: VoyageRunner = _runner_for(v)
	var cid: int = r.player_captain_id
	var sid: int = r.selection.selected_id
	r.submit_player(SimHelpers.sail(v, cid, 0, Vector2i(10, 1)))
	_frames(r, 30)
	assert_true(v.get_state().ended)
	var ship: Ship = v.get_state().first_ship_of(cid)
	assert_eq(r.alpha(), 1.0)
	assert_eq(r.smoothed_position(sid), ship.position)
	assert_almost_eq(r.smoothed_heading(sid), ship.heading, 0.0001)


func test_heading_smoothing_follows_the_short_way_across_the_wrap() -> void:
	var v: Voyage = _voyage()
	var r: VoyageRunner = _runner_for(v)
	var cid: int = r.player_captain_id
	var sid: int = r.selection.selected_id
	var ship: Ship = SimHelpers.put(v, cid, Vector2i(10, 1))
	ship.heading = PI - 0.01
	r._record_previous()
	r.submit_player(SimHelpers.sail(v, cid, 0, Vector2i(0, 0)))  # to the west, slightly north
	r.step_once()
	var prev: float = PI - 0.01
	var now: float = ship.heading
	assert_lt(now, 0.0, "the ship turned across the wrap")
	assert_almost_eq(angle_difference(r.smoothed_heading(sid), prev), 0.0, 0.0001, "alpha 0")
	r._process(0.025)
	var expected: float = prev + angle_difference(prev, now) * 0.5
	assert_almost_eq(angle_difference(r.smoothed_heading(sid), expected), 0.0, 0.0001)
	assert_gt(absf(r.smoothed_heading(sid)), 2.5, "stays near PI, not near 0")


func test_refused_source_commands_are_counted() -> void:
	var v: Voyage = _voyage()
	var replay: Replay = Replay.new()
	replay.commands = [SimHelpers.sail(v, 12345, 0, Vector2i(5, 1)),
		SimHelpers.sail(v, 12345, 1, Vector2i(5, 1))] as Array[Command]
	var r: VoyageRunner = _runner_for(v, ReplayCommandSource.new(replay))
	r.step_once()
	r.step_once()
	assert_eq(r.refused_source_commands, 2)
	assert_push_warning_count(1)


func test_a_ship_appearing_mid_voyage_starts_at_its_spawn_not_at_origin() -> void:
	var v: Voyage = _voyage()
	var r: VoyageRunner = _runner_for(v)
	r.step_once()
	var bought: Ship = SimHelpers.add_ship(v, r.player_captain_id, Vector2i(5, 1))
	assert_eq(r.smoothed_position(bought.id), bought.position, "no slide in from 0,0")
	r._process(0.025)
	assert_eq(r.smoothed_position(bought.id), bought.position)
	r.step_once()
	assert_eq(r.smoothed_position(bought.id), bought.position)


func test_smoothing_is_per_ship_for_one_captain() -> void:
	var v: Voyage = _voyage()
	var r: VoyageRunner = _runner_for(v)
	var first: int = r.selection.selected_id
	var second: Ship = SimHelpers.add_ship(v, r.player_captain_id, Vector2i(5, 1))
	r._record_previous()
	var cmd: Command = SimHelpers.sail(v, r.player_captain_id, 0, Vector2i(10, 1))
	(cmd as ShipCommand).ship_id = first
	r.submit_player(cmd)
	r.step_once()
	assert_eq(r.smoothed_position(second.id), second.position, "idle ship does not move")
	assert_eq(r.smoothed_position(first), Vector2(0.5, 1.5), "moving ship is at alpha 0")


func test_selection_starts_on_the_players_first_ship() -> void:
	var v: Voyage = _voyage()
	var r: VoyageRunner = _runner_for(v)
	assert_eq(r.selection.selected_id, v.get_state().first_ship_of(r.player_captain_id).id)
	assert_eq(r.selected_ship().captain_id, r.player_captain_id)


func test_ai_voyage_drives_rivals_each_step_before_the_sim() -> void:
	var classes: Array[int] = [SLOOP, SLOOP, SLOOP]
	var av: AiVoyage = AiVoyage.create_from_seed(85, 5, 3, 120.0, classes,
			VoyageSetup.default_setup(3))
	var r: VoyageRunner = _runner_for(av.voyage)
	r.ai = av
	for i: int in 40:
		r.step_once()
	assert_gt(av.commands.size(), 0, "the AI was driven by the runner")
	var state: VoyageState = av.voyage.get_state()
	assert_eq(state.tick, 40)
	for cmd: Command in av.commands:
		assert_lt(cmd.tick, 40)
	var moved: bool = false
	for ship: Ship in state.ships:
		if ship.captain_id != r.player_captain_id and not ship.is_stopped():
			moved = true
	assert_true(moved, "an AI order already took effect in its own tick")
