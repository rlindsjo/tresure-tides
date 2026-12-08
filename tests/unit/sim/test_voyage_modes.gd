extends GutTest
## Timer edges for the three modes and the end of the voyage.

const SLOOP: int = ShipClass.Kind.SLOOP
const HOME: Vector2i = Vector2i(0, 1)


func _voyage(seconds: float) -> Voyage:
	var m: SeaMap = SimHelpers.map(SimHelpers.empty_sea(12, 3),
		[HOME, Vector2i(11, 1)] as Array[Vector2i])
	return Voyage.create(m, 1, seconds, [SLOOP, SLOOP] as Array[int])


func _loaded(v: Voyage) -> void:
	v.get_state().first_ship_of(1).cargo = ["wood"] as Array[String]


func test_each_mode_runs_exactly_its_tick_count() -> void:
	var expected: Dictionary = {VoyageMode.SPRINT: 6000, VoyageMode.STANDARD: 12000,
		VoyageMode.LONG_HAUL: 18000}
	for mode: int in VoyageMode.ALL:
		var v: Voyage = _voyage(VoyageMode.seconds(mode))
		assert_eq(v.get_state().duration_ticks, expected[mode])
		SimHelpers.step_n(v, expected[mode] - 1)
		assert_false(v.get_state().ended)
		assert_null(v.result())
		v.step()
		assert_true(v.get_state().ended)
		assert_eq(v.get_state().tick, expected[mode])
		assert_not_null(v.result())


func test_voyage_ended_carries_the_last_tick_run() -> void:
	var v: Voyage = _voyage(VoyageMode.seconds(VoyageMode.SPRINT))
	v.run_until_end()
	var ended: Array[GameEvent] = SimHelpers.of_type(v.drain_events(),
		TimerSystem.EVENT_VOYAGE_ENDED)
	assert_eq(ended.size(), 1)
	assert_eq(ended[0].tick, 5999)


func test_submit_rejects_commands_at_or_after_the_duration() -> void:
	var v: Voyage = _voyage(VoyageMode.seconds(VoyageMode.SPRINT))
	assert_true(v.submit(SimHelpers.sail(v, 1, 5999, Vector2i(5, 1))))
	assert_false(v.submit(SimHelpers.sail(v, 1, 6000, Vector2i(5, 1))))


func test_stepping_after_the_end_changes_nothing() -> void:
	var v: Voyage = _voyage(1.0)
	v.run_until_end()
	var before: String = StateHash.of(v.get_state().to_dict())
	SimHelpers.step_n(v, 5)
	assert_eq(StateHash.of(v.get_state().to_dict()), before)


func test_item_banked_on_the_last_step_counts() -> void:
	# The first item lands on tick 9, the last step of a 10-tick voyage.
	var v: Voyage = _voyage(0.5)
	_loaded(v)
	v.run_until_end()
	var row: Dictionary = v.result().row_for(1)
	assert_eq(row["value"], 1)
	assert_eq(row["unbanked"], 0)


func test_item_one_tick_too_late_is_left_at_sea() -> void:
	# 9 ticks: the last step is tick 8, one before the item lands.
	var v: Voyage = _voyage(0.45)
	assert_eq(v.get_state().duration_ticks, 9)
	_loaded(v)
	v.run_until_end()
	var row: Dictionary = v.result().row_for(1)
	assert_eq(row["value"], 0)
	assert_eq(row["unbanked"], 1)
