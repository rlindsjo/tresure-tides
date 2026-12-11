extends GutTest
## CosmeticRules (docs/specs/m5.md "Cosmetics").

const T0: int = 2000


func _state(gold: int = 500) -> HarbourState:
	var s := HarbourState.new_game()
	s.gold = gold
	s.advance(T0)
	return s


func _buy(s: HarbourState, item: String) -> String:
	return CosmeticRules.buy(s, BuyCosmeticCommand.make(item, T0))


func _place(s: HarbourState, item: String, plot: int) -> String:
	return CosmeticRules.place_statue(s, PlaceStatueCommand.make(item, plot, T0))


## Expects `code` from `run` and no change to the state.
func _rejected(s: HarbourState, run: Callable, code: String) -> void:
	var before: Dictionary = s.to_dict()
	assert_eq(run.call(), code)
	assert_eq(s.to_dict(), before, "rejected %s changed the state" % code)


func test_buy_deducts_gold_and_owns_the_item() -> void:
	var s := _state(50)
	assert_eq(_buy(s, "gold_flag"), "ok")
	assert_eq(s.gold, 10)
	assert_true(s.owned_cosmetics.has("gold_flag"))
	assert_eq(s.flag, "default_flag", "buying does not select")


func test_buy_with_exact_gold() -> void:
	var s := _state(120)
	assert_eq(_buy(s, "captain_statue"), "ok")
	assert_eq(s.gold, 0)


func test_buy_errors() -> void:
	var s := _state(39)
	_rejected(s, _buy.bind(s, "purple_flag"), "unknown_item")
	_rejected(s, _buy.bind(s, "default_flag"), "already_owned")
	_rejected(s, _buy.bind(s, "gold_sail"), "not_enough_resources")
	assert_eq(_buy(s, "red_flag"), "ok")
	_rejected(s, _buy.bind(s, "red_flag"), "already_owned")


func test_buy_runs_advance_first() -> void:
	var s := _state()
	assert_eq(CosmeticRules.buy(s, BuyCosmeticCommand.make("red_sail", T0 + 50)), "ok")
	assert_eq(s.last_seen, T0 + 50)


func test_set_flag_and_sail() -> void:
	var s := _state()
	assert_eq(_buy(s, "black_flag"), "ok")
	assert_eq(_buy(s, "blue_sail"), "ok")
	assert_eq(CosmeticRules.set_flag(s, SetFlagCommand.make("black_flag", T0)), "ok")
	assert_eq(CosmeticRules.set_sail(s, SetSailCommand.make("blue_sail", T0)), "ok")
	assert_eq([s.flag, s.sail], ["black_flag", "blue_sail"])
	assert_eq(CosmeticRules.set_flag(s, SetFlagCommand.make("default_flag", T0)), "ok")
	assert_eq(s.flag, "default_flag")


func test_set_flag_errors() -> void:
	var s := _state()
	assert_eq(_buy(s, "red_sail"), "ok")
	var set_flag := func(item: String) -> String:
		return CosmeticRules.set_flag(s, SetFlagCommand.make(item, T0))
	_rejected(s, set_flag.bind("purple_flag"), "unknown_item")
	_rejected(s, set_flag.bind("red_sail"), "wrong_kind")
	_rejected(s, set_flag.bind("anchor_statue"), "wrong_kind")
	_rejected(s, set_flag.bind("red_flag"), "not_owned")


func test_set_sail_errors() -> void:
	var s := _state()
	assert_eq(_buy(s, "red_flag"), "ok")
	var set_sail := func(item: String) -> String:
		return CosmeticRules.set_sail(s, SetSailCommand.make(item, T0))
	_rejected(s, set_sail.bind("purple_sail"), "unknown_item")
	_rejected(s, set_sail.bind("red_flag"), "wrong_kind")
	_rejected(s, set_sail.bind("red_sail"), "not_owned")


func test_place_statue_on_both_decor_plots() -> void:
	var s := _state()
	assert_eq(_buy(s, "anchor_statue"), "ok")
	assert_eq(_buy(s, "mermaid_statue"), "ok")
	assert_eq(_place(s, "anchor_statue", 7), "ok")
	assert_eq(_place(s, "mermaid_statue", 8), "ok")
	assert_eq(s.statues, {7: "anchor_statue", 8: "mermaid_statue"} as Dictionary[int, String])


func test_placing_a_standing_statue_moves_it() -> void:
	var s := _state()
	assert_eq(_buy(s, "anchor_statue"), "ok")
	assert_eq(_place(s, "anchor_statue", 7), "ok")
	assert_eq(_place(s, "anchor_statue", 7), "ok", "same plot is a no-op")
	assert_eq(_place(s, "anchor_statue", 8), "ok")
	assert_eq(s.statues, {8: "anchor_statue"} as Dictionary[int, String])


func test_place_statue_errors() -> void:
	var s := _state()
	assert_eq(_buy(s, "anchor_statue"), "ok")
	assert_eq(_buy(s, "kraken_statue"), "ok")
	assert_eq(_place(s, "anchor_statue", 7), "ok")
	_rejected(s, _place.bind(s, "golden_statue", 8), "unknown_item")
	_rejected(s, _place.bind(s, "default_flag", 8), "wrong_kind")
	_rejected(s, _place.bind(s, "captain_statue", 8), "not_owned")
	_rejected(s, _place.bind(s, "kraken_statue", 6), "plot_not_decor")
	_rejected(s, _place.bind(s, "kraken_statue", 9), "plot_not_decor")
	_rejected(s, _place.bind(s, "kraken_statue", -1), "plot_not_decor")
	_rejected(s, _place.bind(s, "kraken_statue", 7), "plot_occupied")


func test_statue_placement_survives_a_round_trip() -> void:
	var s := _state()
	assert_eq(_buy(s, "kraken_statue"), "ok")
	assert_eq(_place(s, "kraken_statue", 8), "ok")
	var back: HarbourState = HarbourState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_not_null(back)
	assert_eq(back.to_dict(), s.to_dict())
