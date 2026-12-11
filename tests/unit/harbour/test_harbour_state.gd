extends GutTest


## A busy building record added straight to the state.
func _busy(s: HarbourState, id: String, plot: int, level: int, ready_at: int) -> HarbourBuilding:
	var b := HarbourBuilding.new()
	b.id = id
	b.plot = plot
	b.level = level
	b.upgrade_to = level + 1
	b.ready_at = ready_at
	s.buildings[id] = b
	return b


## A valid dictionary with a producer and a running upgrade.
func _rich_dict() -> Dictionary:
	var s := HarbourState.new_game()
	s.gold = 123
	s.wood = 45
	s.fish = 6
	s.last_seen = 1000
	s.last_credited_serial = 3
	var camp := _busy(s, "lumber_camp", 2, 1, 1200)
	camp.since = 900
	camp.stored = 4
	_busy(s, "fishery", 3, 0, 1100)
	s.owned_cosmetics.append("red_flag")
	s.flag = "red_flag"
	return s.to_dict()


func test_new_game_has_start_stock_and_dock_on_plot_zero() -> void:
	var s := HarbourState.new_game()
	assert_eq([s.gold, s.wood, s.fish], [20, 10, 0])
	assert_eq(s.buildings.size(), 1)
	var dock: HarbourBuilding = s.buildings["dock"]
	assert_eq([dock.plot, dock.level, dock.upgrade_to, dock.ready_at], [0, 1, 0, 0])
	var want: Array[String] = ["dock", "", "", "", "", "", "", "", ""]
	assert_eq(s.plots(), want)
	assert_eq(s.last_seen, 0)
	assert_eq(s.last_credited_serial, 0)
	assert_eq(s.flag, "default_flag")
	assert_eq(s.sail, "default_sail")
	assert_true(s.owned_cosmetics.has("default_flag") and s.owned_cosmetics.has("default_sail"))


func test_advance_finishes_build_exactly_at_ready_at_not_before() -> void:
	var s := HarbourState.new_game()
	_busy(s, "dock", 0, 1, 500)
	s.advance(499)
	assert_eq(s.level_of("dock"), 1)
	assert_eq(s.buildings["dock"].upgrade_to, 2)
	s.advance(500)
	assert_eq(s.level_of("dock"), 2)
	assert_eq([s.buildings["dock"].upgrade_to, s.buildings["dock"].ready_at], [0, 0])
	assert_eq(s.last_seen, 500)


func test_advance_is_idempotent() -> void:
	var s := HarbourState.new_game()
	_busy(s, "tavern", 1, 0, 300)
	s.advance(400)
	var once: Dictionary = s.to_dict()
	s.advance(400)
	assert_eq(s.to_dict(), once)


func test_clock_backwards_passes_no_time_and_keeps_last_seen() -> void:
	var s := HarbourState.new_game()
	s.advance(1000)
	_busy(s, "tavern", 1, 0, 1050)
	s.advance(10)
	assert_eq(s.last_seen, 1000)
	assert_eq(s.level_of("tavern"), 0)
	assert_eq(s.effective_time(10), 1000)
	s.advance(1050)
	assert_eq(s.level_of("tavern"), 1)


## Completion order (ready_at, then id) is not observable: each building settles
## its own production; test_collect.gd covers producers finishing together.
func test_parallel_builds_each_complete_at_their_own_ready_at() -> void:
	var s := HarbourState.new_game()
	_busy(s, "tavern", 1, 0, 100)
	_busy(s, "shipyard", 2, 0, 50)
	_busy(s, "lighthouse", 3, 0, 100)
	_busy(s, "map_maker", 4, 0, 200)
	s.advance(99)
	assert_eq(s.level_of("shipyard"), 1)
	assert_eq(s.level_of("tavern"), 0)
	s.advance(100)
	assert_eq([s.level_of("lighthouse"), s.level_of("tavern"), s.level_of("map_maker")], [1, 1, 0])
	s.advance(200)
	assert_eq(s.level_of("map_maker"), 1)


func test_one_advance_completes_all_due_builds_together() -> void:
	var s := HarbourState.new_game()
	_busy(s, "tavern", 1, 0, 100)
	_busy(s, "shipyard", 2, 0, 50)
	_busy(s, "dock", 0, 1, 75)
	s.advance(10000)
	assert_eq([s.level_of("tavern"), s.level_of("shipyard"), s.level_of("dock")], [1, 1, 2])
	assert_eq(s.last_seen, 10000)


func test_first_build_of_producer_starts_production_at_ready_at() -> void:
	var s := HarbourState.new_game()
	var f := _busy(s, "fishery", 1, 0, 300)
	f.stored = 9
	s.advance(1000)
	assert_eq(f.level, 1)
	assert_eq(f.since, 300)
	assert_eq(f.stored, 0)


func test_producer_upgrade_settles_old_level_then_completes_at_ready_at() -> void:
	var s := HarbourState.new_game()
	s.last_seen = 100
	var camp := _busy(s, "lumber_camp", 1, 1, 300)
	s.advance(300)
	assert_eq([camp.level, camp.upgrade_to, camp.ready_at], [2, 0, 0])
	assert_eq([camp.stored, camp.since], [2, 300])


func test_round_trip_keeps_every_field() -> void:
	var d: Dictionary = _rich_dict()
	var s: HarbourState = HarbourState.from_dict(d)
	assert_not_null(s)
	assert_eq(s.to_dict(), d)
	assert_eq(s.buildings["lumber_camp"].since, 900)
	assert_eq(s.buildings["lumber_camp"].stored, 4)


func test_round_trip_through_json_text() -> void:
	var d: Dictionary = _rich_dict()
	var parsed: Variant = JSON.parse_string(JSON.stringify(d))
	var s: HarbourState = HarbourState.from_dict(parsed)
	assert_not_null(s)
	assert_eq(s.to_dict(), d)


func test_producers_carry_since_and_stored_others_do_not() -> void:
	var d: Dictionary = _rich_dict()
	assert_true(d["buildings"]["lumber_camp"].has("since"))
	assert_false(d["buildings"]["dock"].has("since"))


## Marker value: erase the field instead of setting it.
const ERASE: String = "<erase>"


## Sets (or erases) the field at `path` in a copy of a valid dictionary and
## expects from_dict to fail.
func _rejects(path: Array, value: Variant, why: String) -> void:
	var d: Dictionary = _rich_dict().duplicate(true)
	var node: Dictionary = d
	for i: int in path.size() - 1:
		node = node[path[i]]
	if value is String and value == ERASE:
		node.erase(path[-1])
	else:
		node[path[-1]] = value
	assert_null(HarbourState.from_dict(d), why)


func test_from_dict_rejects_bad_resources() -> void:
	_rejects(["gold"], ERASE, "missing gold")
	_rejects(["wood"], -1, "negative wood")
	_rejects(["fish"], 1000000, "fish over max")
	_rejects(["gold"], 2.5, "fractional gold")
	_rejects(["gold"], "5", "string gold")


func test_from_dict_accepts_whole_floats() -> void:
	var d: Dictionary = _rich_dict()
	d["gold"] = 7.0
	var s: HarbourState = HarbourState.from_dict(d)
	assert_not_null(s)
	assert_eq(s.gold, 7)


func test_from_dict_rejects_bad_counters() -> void:
	_rejects(["last_seen"], -1, "negative last_seen")
	_rejects(["last_seen"], ERASE, "missing last_seen")
	_rejects(["last_credited_serial"], -1, "negative serial")
	_rejects(["last_credited_serial"], null, "null serial")


func test_from_dict_rejects_bad_building_shape() -> void:
	_rejects(["buildings"], [], "buildings not a dict")
	_rejects(["buildings", "dock"], 5, "record not a dict")
	_rejects(["buildings", "dock", "id"], "castle", "unknown id")
	var stray: Dictionary = {"id": "dock", "plot": 5, "level": 1, "upgrade_to": 0, "ready_at": 0}
	_rejects(["buildings", "castle"], stray, "key does not match id")
	_rejects(["buildings", "dock", "level"], ERASE, "missing level")


func test_from_dict_rejects_bad_plots() -> void:
	_rejects(["buildings", "fishery", "plot"], 0, "duplicate plot")
	_rejects(["buildings", "fishery", "plot"], 7, "decor plot")
	_rejects(["buildings", "fishery", "plot"], 9, "plot past 8")
	_rejects(["buildings", "fishery", "plot"], -1, "negative plot")


func test_from_dict_rejects_bad_levels() -> void:
	_rejects(["buildings", "dock", "level"], 4, "level over max")
	_rejects(["buildings", "dock", "level"], -1, "negative level")
	_rejects(["buildings", "lumber_camp", "upgrade_to"], 3, "upgrade_to not level + 1")
	_rejects(["buildings", "lumber_camp", "ready_at"], 0, "upgrading with ready_at 0")
	_rejects(["buildings", "dock", "ready_at"], 50, "idle with ready_at")
	var idle_zero: Dictionary = {"id": "fishery", "plot": 3, "level": 0, "upgrade_to": 0,
		"ready_at": 0, "since": 0, "stored": 0}
	_rejects(["buildings", "fishery"], idle_zero, "level 0 and idle")
	var past_max: Dictionary = {"id": "dock", "plot": 0, "level": 3, "upgrade_to": 4,
		"ready_at": 5}
	_rejects(["buildings", "dock"], past_max, "upgrade past max")


func test_from_dict_rejects_bad_production_fields() -> void:
	_rejects(["buildings", "lumber_camp", "since"], 1001, "since after last_seen")
	_rejects(["buildings", "lumber_camp", "since"], -1, "negative since")
	_rejects(["buildings", "lumber_camp", "stored"], -1, "negative stored")
	_rejects(["buildings", "fishery", "stored"], ERASE, "producer missing stored")
	_rejects(["buildings", "lumber_camp", "since"], ERASE, "producer missing since")


func test_from_dict_rejects_missing_or_fractional_building_fields() -> void:
	for key: String in ["plot", "upgrade_to", "ready_at"]:
		_rejects(["buildings", "lumber_camp", key], ERASE, "missing " + key)
	_rejects(["buildings", "lumber_camp", "ready_at"], 1200.5, "fractional ready_at")
	_rejects(["buildings", "lumber_camp", "stored"], 4.5, "fractional stored")


func test_from_dict_rejects_state_without_dock() -> void:
	_rejects(["buildings", "dock"], ERASE, "no dock")


func test_from_dict_rejects_bad_cosmetics() -> void:
	_rejects(["flag"], "blue_flag", "flag not owned")
	_rejects(["sail"], 3, "sail not a string")
	_rejects(["owned_cosmetics"], ["red_flag"], "selected sail not owned")
	_rejects(["owned_cosmetics"], ["red_flag", "default_sail", 5], "owned item not a string")
	_rejects(["owned_cosmetics"], ["red_flag", "default_sail", "red_flag"], "duplicate owned")
	_rejects(["owned_cosmetics"], ERASE, "missing owned list")
	_rejects(["owned_cosmetics"], ["red_flag", "default_sail"], "default flag not owned")
	var no_default_sail: Array = ["red_flag", "default_flag", "blue_sail"]
	var d: Dictionary = _rich_dict()
	d["owned_cosmetics"] = no_default_sail
	d["sail"] = "blue_sail"
	assert_null(HarbourState.from_dict(d), "default sail not owned")


func test_from_dict_rejects_cosmetics_outside_the_catalog_or_of_wrong_kind() -> void:
	var owned: Array = ["default_flag", "default_sail", "red_flag", "purple_flag"]
	_rejects(["owned_cosmetics"], owned, "owned item not in catalog")
	var d: Dictionary = _rich_dict()
	d["owned_cosmetics"].append("red_sail")
	d["flag"] = "red_sail"
	assert_null(HarbourState.from_dict(d), "a sail selected as flag")
	d["flag"] = "red_flag"
	d["sail"] = "red_flag"
	assert_null(HarbourState.from_dict(d), "a flag selected as sail")
	d["sail"] = "red_sail"
	assert_not_null(HarbourState.from_dict(d), "control: valid selection loads")


## _rich_dict plus two owned statues, one standing on plot 8.
func _statue_dict() -> Dictionary:
	var d: Dictionary = _rich_dict()
	d["owned_cosmetics"].append_array(["anchor_statue", "kraken_statue"])
	d["statues"] = {"8": "anchor_statue"}
	return d


func test_new_game_has_no_statues_and_saves_an_empty_map() -> void:
	var s := HarbourState.new_game()
	assert_eq(s.statues.size(), 0)
	assert_eq(s.to_dict()["statues"], {})


func test_round_trip_with_statues() -> void:
	var d: Dictionary = _statue_dict()
	d["statues"]["7"] = "kraken_statue"
	var s: HarbourState = HarbourState.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_not_null(s)
	assert_eq(s.statues, {7: "kraken_statue", 8: "anchor_statue"})
	assert_eq(s.to_dict(), d)
	assert_eq(s.to_dict()["statues"].keys(), ["7", "8"], "plots in sorted order")


func _rejects_statues(statues: Variant, why: String) -> void:
	var d: Dictionary = _statue_dict()
	d["statues"] = statues
	assert_null(HarbourState.from_dict(d), why)


func test_from_dict_rejects_bad_statues() -> void:
	var d: Dictionary = _statue_dict()
	d.erase("statues")
	assert_null(HarbourState.from_dict(d), "missing statues")
	_rejects_statues([], "statues not a dict")
	_rejects_statues({"6": "anchor_statue"}, "building plot")
	_rejects_statues({"9": "anchor_statue"}, "plot past 8")
	_rejects_statues({"07": "anchor_statue"}, "non-canonical plot key")
	_rejects_statues({"x": "anchor_statue"}, "plot not a number")
	_rejects_statues({7: "anchor_statue"}, "int key")
	_rejects_statues({"8": 3}, "item not a string")
	_rejects_statues({"8": "captain_statue"}, "statue not owned")
	_rejects_statues({"8": "red_flag"}, "not a statue")
	_rejects_statues({"7": "anchor_statue", "8": "anchor_statue"}, "one statue on two plots")
	assert_not_null(HarbourState.from_dict(_statue_dict()), "control: valid statues load")
