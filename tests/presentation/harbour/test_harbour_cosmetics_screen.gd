extends GutTest
## Buying and using cosmetics on the harbour screen.

const T0: int = 100000

var _screen: HarbourScreen
var _state: HarbourState


func before_each() -> void:
	_state = HarbourState.new_game()
	_state.last_seen = T0
	var window := SubViewport.new()
	window.size = Vector2i(1280, 720)
	add_child_autofree(window)
	_screen = HarbourScreen.new()
	window.add_child(_screen)
	_screen.clock = func() -> int: return T0
	_screen.setup(_state)


func _visible_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for node: Node in _screen.find_children("*", "Button", true, false):
		if (node as Button).is_visible_in_tree():
			out.append(node)
	return out


func test_buying_and_using_a_flag_saves_and_changes_the_state() -> void:
	_state.gold = 10
	var saves: Array[int] = []
	_screen.changed.connect(func() -> void: saves.append(1))
	_screen.show_cosmetics()
	await wait_frames(3)
	assert_true(_screen.build_panel.visible)
	_screen.build_panel.cosmetic_requested.emit(CosmeticLook.ACT_BUY, "red_flag", -1)
	assert_eq(_state.gold, 0)
	assert_true(_state.owned_cosmetics.has("red_flag"))
	_screen.build_panel.cosmetic_requested.emit(CosmeticLook.ACT_SELECT, "red_flag", -1)
	assert_eq(_state.flag, "red_flag")
	assert_eq(saves.size(), 2)
	_screen.build_panel.cosmetic_requested.emit(CosmeticLook.ACT_BUY, "gold_flag", -1)
	assert_eq(saves.size(), 2, "a refused purchase does not save")
	assert_false(_state.owned_cosmetics.has("gold_flag"))


func test_a_sail_is_bought_and_selected() -> void:
	_state.gold = 15
	_screen.show_cosmetics()
	_screen.build_panel.cosmetic_requested.emit(CosmeticLook.ACT_BUY, "blue_sail", -1)
	_screen.build_panel.cosmetic_requested.emit(CosmeticLook.ACT_SELECT, "blue_sail", -1)
	assert_eq(_state.sail, "blue_sail")
	assert_eq(CosmeticLook.ship_look(_state)["sail"], "blue_sail")


func test_a_statue_is_bought_and_placed_on_the_tapped_decoration_plot() -> void:
	_state.gold = 60
	_screen.select_plot(8)
	await wait_frames(3)
	_screen.build_panel.cosmetic_requested.emit(CosmeticLook.ACT_BUY, "anchor_statue", 8)
	_screen.build_panel.cosmetic_requested.emit(CosmeticLook.ACT_SELECT, "anchor_statue", 8)
	assert_eq(_state.statues.get(8, ""), "anchor_statue")


func test_the_shop_buttons_are_touch_targets_and_a_plot_tap_closes_the_shop() -> void:
	_screen.show_cosmetics()
	await wait_frames(3)
	for button: Button in _visible_buttons():
		assert_gte(button.size.y, HarbourButton.MIN_HEIGHT, button.text)
	_screen.select_plot(1)
	await wait_frames(2)
	assert_true(_screen.build_panel.visible)
	assert_eq(HarbourPanelState.for_plot(_state, 1, T0)["title"], "Free plot")
