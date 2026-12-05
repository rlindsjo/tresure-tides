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
	var cmds: Array[Command] = [SimHelpers.sail(cid, 3, Vector2i(10, 1))]
	var replay: Replay = Replay.new()
	replay.commands = cmds
	var r: VoyageRunner = _runner_for(v, ReplayCommandSource.new(replay))
	var ship: Ship = v.get_state().get_ship(cid)
	for i: int in 3:
		r.step_once()
	assert_eq(ship.position, Vector2(0.5, 1.5), "nothing before tick 3")
	assert_eq(ship.order_kind, Ship.OrderKind.NONE)
	r.step_once()
	assert_ne(ship.order_kind, Ship.OrderKind.NONE, "order applied on tick 3")


func test_replay_source_keeps_file_order_within_a_tick() -> void:
	var replay: Replay = Replay.new()
	replay.commands = [SimHelpers.sail(1, 2, Vector2i(1, 1)),
		SimHelpers.sail(1, 5, Vector2i(2, 1)),
		SimHelpers.sail(1, 2, Vector2i(3, 1))] as Array[Command]
	var src := ReplayCommandSource.new(replay)
	var at2: Array[Command] = src.commands_for_tick(2)
	assert_eq(at2.size(), 2)
	assert_eq((at2[0] as SailToCommand).target, Vector2i(1, 1))
	assert_eq((at2[1] as SailToCommand).target, Vector2i(3, 1))
	assert_eq(src.commands_for_tick(3).size(), 0)


func test_replay_runner_rejects_player_commands() -> void:
	var r: VoyageRunner = _runner_for(_voyage(), ReplayCommandSource.new(Replay.new()))
	assert_false(r.submit_player(SimHelpers.sail(0, 0, Vector2i(5, 1))))


func test_player_commands_are_stamped_with_player_and_next_tick() -> void:
	var v: Voyage = _voyage()
	var r: VoyageRunner = _runner_for(v)
	_frames(r, 4)
	var cmd: SailToCommand = SimHelpers.sail(999, 0, Vector2i(10, 1))
	assert_true(r.submit_player(cmd))
	assert_eq(cmd.captain_id, r.player_captain_id)
	assert_eq(cmd.captain_id, v.get_state().captain_for_slot(0).id)
	assert_eq(cmd.tick, 4)
	r.step_once()
	assert_ne(v.get_state().get_ship(r.player_captain_id).order_kind, Ship.OrderKind.NONE)


func test_smoothing_is_previous_at_alpha_0_and_current_at_alpha_1() -> void:
	var v: Voyage = _voyage()
	var r: VoyageRunner = _runner_for(v)
	var cid: int = r.player_captain_id
	var start: Vector2 = v.get_state().get_ship(cid).position
	assert_eq(r.smoothed_position(cid), start, "before the first step")
	r.submit_player(SimHelpers.sail(cid, 0, Vector2i(10, 1)))
	r.step_once()
	var now: Vector2 = v.get_state().get_ship(cid).position
	assert_ne(now, start)
	assert_eq(r.alpha(), 0.0)
	assert_eq(r.smoothed_position(cid), start)
	r._process(0.025)
	assert_almost_eq(r.alpha(), 0.5, 0.0001)
	assert_almost_eq(r.smoothed_position(cid).x, (start.x + now.x) / 2.0, 0.0001)
	r._accumulator_us = VoyageRunner.TICK_US
	assert_eq(r.smoothed_position(cid), now)
	assert_almost_eq(r.smoothed_heading(cid), v.get_state().get_ship(cid).heading, 0.0001)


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
