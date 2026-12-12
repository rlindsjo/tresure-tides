extends GutTest
## HarbourRules.collect and production settled by advance (docs/specs/m5.md
## "Production", "Clock and advance").

const HOUR: int = 3600
const T0: int = 10000


## New game at T0 with a lumber camp (level 1, since T0) on plot 1.
func _with_camp() -> HarbourState:
	var s := HarbourState.new_game()
	s.gold = 100
	s.advance(T0)
	assert_eq(HarbourRules.build(s, BuildCommand.make("lumber_camp", 1, T0)), "ok")
	return s


func _collect(s: HarbourState, id: String, now: int) -> String:
	return HarbourRules.collect(s, CollectCommand.make(id, now))


## A producer record with a running build, added straight to the state.
func _producer(s: HarbourState, id: String, plot: int, level: int, since: int,
		ready_at: int) -> HarbourBuilding:
	var b := HarbourBuilding.new()
	b.id = id
	b.plot = plot
	b.level = level
	b.since = since
	b.upgrade_to = level + 1
	b.ready_at = ready_at
	s.buildings[id] = b
	return b


func test_collect_moves_offline_accrual_into_stock() -> void:
	var s := _with_camp()
	assert_eq(_collect(s, "lumber_camp", T0 + 2 * HOUR), "ok")
	assert_eq(s.wood, 10 + 48)
	assert_eq(s.buildings["lumber_camp"].stored, 0)
	assert_eq(s.buildings["lumber_camp"].since, T0 + 2 * HOUR)
	assert_eq(s.last_seen, T0 + 2 * HOUR)


func test_fishery_fills_fish() -> void:
	var s := HarbourState.new_game()
	s.gold = 100
	s.wood = 100
	assert_eq(HarbourRules.build(s, BuildCommand.make("fishery", 2, T0)), "ok")
	assert_eq(_collect(s, "fishery", T0 + 1800), "ok")
	assert_eq([s.wood, s.fish], [96, 10])


func test_collect_at_exact_second_a_unit_completes() -> void:
	var s := _with_camp()
	assert_eq(_collect(s, "lumber_camp", T0 + 149), "ok")
	assert_eq(s.wood, 10)
	assert_eq(_collect(s, "lumber_camp", T0 + 150), "ok")
	assert_eq(s.wood, 11)


func test_remainder_kept_across_collects() -> void:
	var s := _with_camp()
	assert_eq(_collect(s, "lumber_camp", T0 + 200), "ok")
	assert_eq(_collect(s, "lumber_camp", T0 + 300), "ok")
	assert_eq(s.wood, 12)
	assert_eq(s.buildings["lumber_camp"].since, T0 + 300)


func test_eight_hour_cap_and_overflow_lost() -> void:
	var s := _with_camp()
	assert_eq(_collect(s, "lumber_camp", T0 + 20 * HOUR + 149), "ok")
	assert_eq(s.wood, 10 + 192)
	assert_eq(s.buildings["lumber_camp"].since, T0 + 20 * HOUR + 149)
	assert_eq(_collect(s, "lumber_camp", T0 + 20 * HOUR + 150), "ok")
	assert_eq(s.wood, 10 + 192, "the remainder before the cap was lost")


func test_collect_with_nothing_stored_is_a_no_op() -> void:
	var s := _with_camp()
	s.advance(T0 + 10)
	var before: Dictionary = s.to_dict()
	assert_eq(_collect(s, "lumber_camp", T0 + 10), "ok")
	assert_eq(s.to_dict(), before)


func test_clock_backwards_during_accrual_gives_nothing() -> void:
	var s := _with_camp()
	assert_eq(_collect(s, "lumber_camp", T0 + 300), "ok")
	assert_eq(_collect(s, "lumber_camp", T0 - 5000), "ok")
	assert_eq(s.wood, 12)
	assert_eq([s.last_seen, s.buildings["lumber_camp"].since], [T0 + 300, T0 + 300])
	assert_eq(_collect(s, "lumber_camp", T0 + 450), "ok")
	assert_eq(s.wood, 13)


func test_collect_with_earlier_now_settles_up_to_last_seen() -> void:
	var s := _with_camp()
	assert_eq(_collect(s, "lumber_camp", T0 + 300), "ok")
	s.advance(T0 + 1000)
	assert_eq(_collect(s, "lumber_camp", T0 + 500), "ok")
	# 700 s since T0 + 300 at 150 s -> 4 units, since T0 + 900.
	assert_eq(s.wood, 10 + 2 + 4)
	assert_eq([s.last_seen, s.buildings["lumber_camp"].since], [T0 + 1000, T0 + 900])


func test_collect_clamps_stock_at_resource_max() -> void:
	var s := _with_camp()
	s.wood = BuildingData.RESOURCE_MAX - 3
	assert_eq(_collect(s, "lumber_camp", T0 + HOUR), "ok")
	assert_eq(s.wood, BuildingData.RESOURCE_MAX)
	assert_eq(s.buildings["lumber_camp"].stored, 0)


func test_level_change_mid_accrual_settles_old_rate_at_ready_at() -> void:
	var s := HarbourState.new_game()
	s.advance(T0)
	_producer(s, "lumber_camp", 1, 1, T0 - 1000, T0 + 1000)
	assert_eq(_collect(s, "lumber_camp", T0 + 2000), "ok")
	# Old rate 150 s: 2000 s -> 13 units, since T0 + 950; new rate 100 s: 1050 s -> 10.
	assert_eq(s.wood, 10 + 13 + 10)
	assert_eq(s.buildings["lumber_camp"].level, 2)
	assert_eq(s.buildings["lumber_camp"].since, T0 + 1950)


func test_stored_above_new_cap_is_kept_through_upgrade_and_collected() -> void:
	var s := HarbourState.new_game()
	s.advance(T0)
	var b := _producer(s, "fishery", 2, 2, T0, T0 + 100)
	b.stored = 500
	assert_eq(_collect(s, "fishery", T0 + HOUR), "ok")
	# Level 3 caps at 338, below the 500 already stored: kept, nothing added.
	assert_eq(s.fish, 500)
	assert_eq(_collect(s, "fishery", T0 + HOUR + 85), "ok")
	assert_eq(s.fish, 501, "after collecting, production resumes")


func test_two_producers_finishing_together_each_settle_at_ready_at() -> void:
	var s := HarbourState.new_game()
	s.advance(T0)
	_producer(s, "lumber_camp", 1, 1, T0, T0 + 900)
	_producer(s, "fishery", 2, 1, T0, T0 + 900)
	s.advance(T0 + 1800)
	assert_eq([s.buildings["lumber_camp"].stored, s.buildings["fishery"].stored], [6, 5],
		"advance settles only up to ready_at")
	assert_eq(_collect(s, "lumber_camp", T0 + 1800), "ok")
	assert_eq(_collect(s, "fishery", T0 + 1800), "ok")
	assert_eq([s.wood, s.fish], [10 + 6 + 9, 5 + 7])
	assert_eq(s.buildings["fishery"].since, T0 + 1740)


func test_producers_finishing_at_different_times_settle_at_their_own_ready_at() -> void:
	var s := HarbourState.new_game()
	s.advance(T0)
	_producer(s, "lumber_camp", 1, 1, T0, T0 + 300)
	_producer(s, "fishery", 2, 2, T0, T0 + 1200)
	assert_eq(_collect(s, "lumber_camp", T0 + 2400), "ok")
	assert_eq(_collect(s, "fishery", T0 + 2400), "ok")
	# Lumber: 2 units at 150 s, then 2100 s at 100 s -> 21. Fishery: 10 at 120 s, then 1200 s at 85 s -> 14.
	assert_eq([s.wood, s.fish], [10 + 23, 24])


func test_first_build_of_producer_accrues_from_ready_at() -> void:
	var s := HarbourState.new_game()
	s.advance(T0)
	_producer(s, "fishery", 2, 0, 0, T0 + 600)
	assert_eq(_collect(s, "fishery", T0 + 960), "ok")
	assert_eq(s.fish, 2)


func test_collect_errors() -> void:
	var s := _with_camp()
	assert_eq(_collect(s, "castle", T0), "unknown_building")
	assert_eq(_collect(s, "dock", T0), "not_producer")
	assert_eq(_collect(s, "fishery", T0), "not_built")
	_producer(s, "fishery", 2, 0, 0, T0 + 600)
	assert_eq(_collect(s, "fishery", T0 + 10), "not_built")


func test_upgrading_producer_can_be_collected() -> void:
	var s := HarbourState.new_game()
	s.advance(T0)
	_producer(s, "lumber_camp", 1, 1, T0, T0 + 5000)
	assert_eq(_collect(s, "lumber_camp", T0 + 300), "ok")
	assert_eq(s.wood, 12)
	assert_eq(s.buildings["lumber_camp"].upgrade_to, 2)


func test_collect_command_round_trip_and_malformed() -> void:
	var d: Dictionary = CollectCommand.make("fishery", 77).to_dict()
	assert_eq(d, {"type": "collect", "now": 77, "building": "fishery"})
	var back: HarbourCommand = HarbourCommand.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_true(back is CollectCommand)
	assert_eq(back.to_dict(), d)
	assert_null(HarbourCommand.from_dict({"type": "collect", "now": 77}))
	assert_null(HarbourCommand.from_dict({"type": "collect", "now": 77, "building": 3}))
	assert_null(HarbourCommand.from_dict({"type": "collect", "building": "fishery"}))
