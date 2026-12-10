extends GutTest

const T0: int = 1000


## A new game with plenty of stock, already advanced to T0.
func _rich() -> HarbourState:
	var s := HarbourState.new_game()
	s.gold = 10000
	s.wood = 10000
	s.fish = 10000
	s.advance(T0)
	return s


func _build(s: HarbourState, id: String, plot: int, now: int) -> String:
	return HarbourRules.build(s, BuildCommand.make(id, plot, now))


## Expects `code` and an unchanged state (compared after the command's advance).
func _rejected(s: HarbourState, id: String, plot: int, code: String) -> void:
	s.advance(s.last_seen)
	var before: Dictionary = s.to_dict()
	assert_eq(_build(s, id, plot, s.last_seen), code, "%s on %d" % [id, plot])
	assert_eq(s.to_dict(), before, "rejected %s changed the state" % code)


func test_every_building_built_to_max_with_exact_costs() -> void:
	var s := _rich()
	var now: int = T0
	var plot: int = 1
	for id: String in BuildingData.IDS:
		var start: int = s.level_of(id)
		for lv: int in range(start + 1, BuildingData.max_level(id) + 1):
			var c: Array[int] = BuildingData.cost(id, lv)
			var stock: Array[int] = [s.gold, s.wood, s.fish]
			assert_eq(_build(s, id, plot, now), "ok", "%s -> %d" % [id, lv])
			assert_eq([s.gold, s.wood, s.fish],
				[stock[0] - c[0], stock[1] - c[1], stock[2] - c[2]], "%s -> %d cost" % [id, lv])
			now += BuildingData.build_seconds(id, lv)
			s.advance(now)
			assert_eq(s.level_of(id), lv, "%s reached %d" % [id, lv])
		if id != "dock":
			plot += 1
	for id: String in BuildingData.IDS:
		assert_eq(s.level_of(id), BuildingData.max_level(id), id)
	assert_eq([s.gold, s.wood, s.fish], [10000 - 510, 10000 - 327, 10000 - 48])


func test_first_build_sets_plot_target_and_ready_at() -> void:
	var s := _rich()
	assert_eq(_build(s, "shipyard", 4, T0), "ok")
	var b: HarbourBuilding = s.buildings["shipyard"]
	assert_eq([b.plot, b.level, b.upgrade_to, b.ready_at], [4, 0, 1, T0 + 30])
	assert_eq(s.plots()[4], "shipyard")


func test_build_finishes_exactly_at_ready_at_not_a_second_before() -> void:
	var s := _rich()
	assert_eq(_build(s, "dock", 0, T0), "ok")
	s.advance(T0 + 59)
	assert_eq(s.level_of("dock"), 1)
	s.advance(T0 + 60)
	assert_eq(s.level_of("dock"), 2)


func test_instant_builds_apply_at_once() -> void:
	var s := _rich()
	assert_eq(_build(s, "lumber_camp", 1, T0), "ok")
	assert_eq(_build(s, "fishery", 2, T0), "ok")
	for id: String in ["lumber_camp", "fishery"]:
		var b: HarbourBuilding = s.buildings[id]
		assert_eq([b.level, b.upgrade_to, b.ready_at], [1, 0, 0], id)
		assert_eq([b.since, b.stored], [T0, 0], id)


func test_command_advances_state_first() -> void:
	var s := _rich()
	assert_eq(_build(s, "dock", 0, T0), "ok")
	assert_eq(_build(s, "dock", 0, T0 + 60), "ok")
	assert_eq(s.buildings["dock"].upgrade_to, 3)
	assert_eq(s.buildings["dock"].ready_at, T0 + 60 + 180)
	assert_eq(s.last_seen, T0 + 60)


func test_parallel_builds_run_at_once_and_finish_on_their_own_times() -> void:
	var s := _rich()
	assert_eq(_build(s, "shipyard", 1, T0), "ok")
	assert_eq(_build(s, "lighthouse", 2, T0), "ok")
	assert_eq(_build(s, "tavern", 3, T0), "ok")
	s.advance(T0 + 30)
	assert_eq([s.level_of("shipyard"), s.level_of("lighthouse"), s.level_of("tavern")], [1, 0, 0])
	s.advance(T0 + 60)
	assert_eq([s.level_of("lighthouse"), s.level_of("tavern")], [1, 1])


func test_clock_backwards_uses_last_seen() -> void:
	var s := _rich()
	assert_eq(_build(s, "shipyard", 1, 5), "ok")
	assert_eq(s.buildings["shipyard"].ready_at, T0 + 30)
	assert_eq(s.last_seen, T0)


func test_unknown_building() -> void:
	_rejected(_rich(), "castle", 1, "unknown_building")


func test_unknown_building_comes_before_plot_errors() -> void:
	_rejected(_rich(), "castle", 99, "unknown_building")


func test_max_level() -> void:
	var s := _rich()
	s.buildings["dock"].level = 3
	_rejected(s, "dock", 0, "max_level")


func test_max_level_comes_before_resources() -> void:
	var s := _rich()
	s.buildings["dock"].level = 3
	s.gold = 0
	_rejected(s, "dock", 0, "max_level")


func test_under_construction() -> void:
	var s := _rich()
	assert_eq(_build(s, "dock", 0, T0), "ok")
	_rejected(s, "dock", 0, "under_construction")


func test_under_construction_comes_before_resources() -> void:
	var s := _rich()
	assert_eq(_build(s, "dock", 0, T0), "ok")
	s.gold = 0
	_rejected(s, "dock", 0, "under_construction")


func test_under_construction_first_build_ignores_plot() -> void:
	var s := _rich()
	assert_eq(_build(s, "tavern", 2, T0), "ok")
	_rejected(s, "tavern", 99, "under_construction")


func test_busy_last_upgrade_is_under_construction_then_max_level() -> void:
	var s := _rich()
	assert_eq(_build(s, "lighthouse", 2, T0), "ok")
	s.advance(T0 + 60)
	assert_eq(_build(s, "lighthouse", 2, T0 + 60), "ok")
	# Level 1 upgrading to 2 (max 2): the next target 2 is within max, so busy wins.
	_rejected(s, "lighthouse", 2, "under_construction")
	s.advance(T0 + 60 + 180)
	_rejected(s, "lighthouse", 2, "max_level")


func test_unknown_plot() -> void:
	_rejected(_rich(), "tavern", 9, "unknown_plot")
	_rejected(_rich(), "tavern", -1, "unknown_plot")


func test_plot_not_buildable() -> void:
	_rejected(_rich(), "tavern", 7, "plot_not_buildable")
	_rejected(_rich(), "tavern", 8, "plot_not_buildable")


func test_plot_occupied() -> void:
	var s := _rich()
	_rejected(s, "tavern", 0, "plot_occupied")
	assert_eq(_build(s, "shipyard", 3, T0), "ok")
	_rejected(s, "tavern", 3, "plot_occupied")


func test_plot_errors_come_before_resources() -> void:
	var s := _rich()
	s.gold = 0
	_rejected(s, "tavern", 9, "unknown_plot")
	_rejected(s, "tavern", 8, "plot_not_buildable")
	_rejected(s, "tavern", 0, "plot_occupied")


func test_upgrade_ignores_plot() -> void:
	var s := _rich()
	assert_eq(_build(s, "dock", 99, T0), "ok")
	assert_eq(s.buildings["dock"].plot, 0)


func test_not_enough_resources_for_each_kind() -> void:
	for k: int in 3:
		var s := _rich()
		var c: Array[int] = BuildingData.cost("tavern", 1)
		s.gold = c[0] - (1 if k == 0 else 0)
		s.wood = c[1] - (1 if k == 1 else 0)
		s.fish = c[2] - (1 if k == 2 else 0)
		_rejected(s, "tavern", 1, "not_enough_resources")


func test_exact_resources_are_enough() -> void:
	var s := _rich()
	var c: Array[int] = BuildingData.cost("tavern", 1)
	s.gold = c[0]
	s.wood = c[1]
	s.fish = c[2]
	assert_eq(_build(s, "tavern", 1, T0), "ok")
	assert_eq([s.gold, s.wood, s.fish], [0, 0, 0])


func test_new_game_can_build_lumber_camp_but_not_shipyard() -> void:
	var s := HarbourState.new_game()
	assert_eq(HarbourRules.build(s, BuildCommand.make("shipyard", 1, 0)), "not_enough_resources")
	assert_eq(HarbourRules.build(s, BuildCommand.make("lumber_camp", 1, 0)), "ok")
	assert_eq(s.gold, 10)


func test_build_command_round_trip() -> void:
	var c := BuildCommand.make("tavern", 3, 12345)
	var d: Dictionary = c.to_dict()
	assert_eq(d, {"type": "build", "now": 12345, "building": "tavern", "plot": 3})
	var back: HarbourCommand = HarbourCommand.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_true(back is BuildCommand)
	assert_eq(back.to_dict(), d)


func test_build_command_from_dict_rejects_malformed() -> void:
	var good: Dictionary = BuildCommand.make("tavern", 3, 10).to_dict()
	var bad: Array[Dictionary] = []
	for key: String in ["type", "now", "building", "plot"]:
		var d: Dictionary = good.duplicate()
		d.erase(key)
		bad.append(d)
	bad.append(good.merged({"type": "demolish"}, true))
	bad.append(good.merged({"now": -1}, true))
	bad.append(good.merged({"now": 1.5}, true))
	bad.append(good.merged({"plot": "3"}, true))
	bad.append(good.merged({"plot": 3.5}, true))
	bad.append(good.merged({"building": 4}, true))
	for d: Dictionary in bad:
		assert_null(HarbourCommand.from_dict(d), str(d))
