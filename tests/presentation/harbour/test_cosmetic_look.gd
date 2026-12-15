extends GutTest

const T0: int = 1000


func _row(rows: Array[Dictionary], id: String) -> Dictionary:
	for r: Dictionary in rows:
		if r["id"] == id:
			return r
	return {}


func test_colors_and_names() -> void:
	assert_eq(CosmeticLook.color_of("blue_flag"), CosmeticLook.COLORS["blue"])
	assert_eq(CosmeticLook.color_of("gold_sail"), CosmeticLook.COLORS["gold"])
	assert_eq(CosmeticLook.color_of(CosmeticData.DEFAULT_FLAG), CosmeticLook.DEFAULT_COLOR)
	assert_eq(CosmeticLook.name_of("kraken_statue"), "Kraken Statue")
	for id: String in CosmeticData.ITEMS.keys():
		if CosmeticData.kind_of(id) != CosmeticData.STATUE and id != CosmeticData.DEFAULT_FLAG \
				and id != CosmeticData.DEFAULT_SAIL:
			assert_ne(CosmeticLook.color_of(id), CosmeticLook.DEFAULT_COLOR, id)


func test_flag_rows_default_selected_others_bought() -> void:
	var s: HarbourState = HarbourState.new_game()
	s.gold = 0
	var rows: Array[Dictionary] = CosmeticLook.rows(s, CosmeticData.FLAG)
	assert_eq(rows.size(), 6)
	assert_eq(_row(rows, CosmeticData.DEFAULT_FLAG)["action"], CosmeticLook.ACT_NONE)
	var red: Dictionary = _row(rows, "red_flag")
	assert_eq(red["action"], CosmeticLook.ACT_BUY)
	assert_false(red["enabled"], "no gold")
	s.gold = 10
	assert_true(_row(CosmeticLook.rows(s, CosmeticData.FLAG), "red_flag")["enabled"])
	assert_false(_row(CosmeticLook.rows(s, CosmeticData.FLAG), "blue_flag")["enabled"])


func test_owned_item_is_selectable_and_selected_one_is_not() -> void:
	var s: HarbourState = HarbourState.new_game()
	s.gold = 10
	assert_eq(CosmeticRules.buy(s, BuyCosmeticCommand.make("red_sail", T0)), HarbourRules.OK)
	var row: Dictionary = _row(CosmeticLook.rows(s, CosmeticData.SAIL), "red_sail")
	assert_eq(row["action"], CosmeticLook.ACT_SELECT)
	assert_true(row["enabled"])
	CosmeticRules.set_sail(s, SetSailCommand.make("red_sail", T0))
	assert_eq(_row(CosmeticLook.rows(s, CosmeticData.SAIL), "red_sail")["action"], CosmeticLook.ACT_NONE)
	assert_eq(_row(CosmeticLook.rows(s, CosmeticData.SAIL), CosmeticData.DEFAULT_SAIL)["action"],
			CosmeticLook.ACT_SELECT)


func test_statue_rows_mark_the_statue_on_this_plot_only() -> void:
	var s: HarbourState = HarbourState.new_game()
	s.gold = 60
	CosmeticRules.buy(s, BuyCosmeticCommand.make("anchor_statue", T0))
	CosmeticRules.place_statue(s, PlaceStatueCommand.make("anchor_statue", 7, T0))
	assert_eq(_row(CosmeticLook.statue_rows(s, 7), "anchor_statue")["text"], "Placed here")
	assert_eq(_row(CosmeticLook.statue_rows(s, 8), "anchor_statue")["action"], CosmeticLook.ACT_SELECT)
	assert_eq(CosmeticLook.statue_rows(s, 8).size(), 4)


func test_ship_look_and_custom_checks() -> void:
	var s: HarbourState = HarbourState.new_game()
	var look: Dictionary = CosmeticLook.ship_look(s)
	assert_false(CosmeticLook.has_custom_sail(look))
	assert_false(CosmeticLook.has_custom_flag(look))
	assert_false(CosmeticLook.has_custom_sail({}))
	assert_true(CosmeticLook.has_custom_sail({"sail": "gold_sail"}))
	assert_true(CosmeticLook.has_custom_flag({"flag": "black_flag"}))
	assert_false(CosmeticLook.has_custom_flag({"flag": "gold_sail"}), "wrong kind")


func test_panel_state_cosmetics_and_decor_rows() -> void:
	var s: HarbourState = HarbourState.new_game()
	var info: Dictionary = HarbourPanelState.for_cosmetics(s)
	assert_eq(info["kind"], HarbourPanelState.KIND_COSMETICS)
	assert_eq(info["flags"].size(), 6)
	assert_eq(info["sails"].size(), 6)
	assert_eq(HarbourPanelState.for_plot(s, 7, T0)["rows"].size(), 4)
