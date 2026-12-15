class_name HarbourScreen
extends Node2D
## Interactive harbour: the HarbourView, the build/upgrade panel and the "While
## you were away" box. A tap on a plot opens the panel (HarbourPanelState decides
## what it shows); its buttons call HarbourRules. `system_now` is the only
## harbour code that reads the system clock. The view is scaled and centred to
## fill the window (HarbourLayout.fit).

## A build or collect succeeded, so the state should be saved.
signal changed
signal back_requested

const REFRESH_SECONDS: float = 0.5
const BACK_SIZE: Vector2 = Vector2(120.0, 56.0)

var state: HarbourState
var view: HarbourView
var selected_plot: int = -1
var back_button: Button
var cosmetics_button: Button
var build_panel: HarbourBuildPanel
var away_panel: HarbourAwayPanel
## Overridable time source (whole Unix seconds); captures and tests set it.
var clock: Callable = system_now

var _layer: CanvasLayer
var _since_refresh: float = 0.0
var _message: String = ""
## The flags and sails panel shows instead of a plot's panel.
var _cosmetics_open: bool = false


## The real time in whole Unix seconds.
static func system_now() -> int:
	return int(Time.get_unix_time_from_system())


func setup(harbour: HarbourState) -> void:
	state = harbour
	# Builds that finished while away show at once.
	state.advance(clock.call())
	_add_backdrop()
	view = HarbourView.new()
	add_child(view)
	view.setup(state)
	_fit_view()
	get_viewport().size_changed.connect(_fit_view)
	_layer = CanvasLayer.new()
	add_child(_layer)
	_add_back_button()
	_add_cosmetics_button()
	build_panel = HarbourBuildPanel.new()
	build_panel.visible = false
	build_panel.build_requested.connect(_build)
	build_panel.collect_requested.connect(_collect)
	build_panel.cosmetic_requested.connect(_cosmetic)
	build_panel.close_requested.connect(select_plot.bind(-1))
	_layer.add_child(build_panel)
	# Last, so that it covers the Back button and the build panel.
	away_panel = HarbourAwayPanel.new()
	_layer.add_child(away_panel)


## Sea all around the view, behind it, for windows of another shape.
func _add_backdrop() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	var sea := ColorRect.new()
	sea.color = HarbourView.SEA
	sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sea.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(sea)


func _add_back_button() -> void:
	back_button = HarbourButton.make("Back")
	back_button.custom_minimum_size = BACK_SIZE
	back_button.add_theme_font_size_override("font_size", 24)
	back_button.anchor_left = 1.0
	back_button.anchor_right = 1.0
	back_button.offset_left = -BACK_SIZE.x - PanelStyle.SCREEN_MARGIN
	back_button.offset_right = -PanelStyle.SCREEN_MARGIN
	back_button.offset_top = PanelStyle.SCREEN_MARGIN
	back_button.offset_bottom = PanelStyle.SCREEN_MARGIN + BACK_SIZE.y
	back_button.pressed.connect(back_requested.emit)
	_layer.add_child(back_button)


func _add_cosmetics_button() -> void:
	cosmetics_button = HarbourButton.make("Flags")
	cosmetics_button.custom_minimum_size = BACK_SIZE
	cosmetics_button.add_theme_font_size_override("font_size", 24)
	cosmetics_button.anchor_left = 1.0
	cosmetics_button.anchor_right = 1.0
	cosmetics_button.offset_left = -BACK_SIZE.x - PanelStyle.SCREEN_MARGIN
	cosmetics_button.offset_right = -PanelStyle.SCREEN_MARGIN
	cosmetics_button.offset_top = PanelStyle.SCREEN_MARGIN * 2.0 + BACK_SIZE.y
	cosmetics_button.offset_bottom = PanelStyle.SCREEN_MARGIN * 2.0 + BACK_SIZE.y * 2.0
	cosmetics_button.pressed.connect(show_cosmetics)
	_layer.add_child(cosmetics_button)


func _fit_view() -> void:
	if is_inside_tree():
		view.transform = HarbourLayout.fit(get_viewport_rect().size)


func _unhandled_input(event: InputEvent) -> void:
	if away_panel != null and away_panel.visible:
		return
	var pos: Vector2
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		pos = event.position
	else:
		return
	var world: Vector2 = get_canvas_transform().affine_inverse() * pos
	select_plot(HarbourLayout.plot_at(view.to_local(world)))


## Opens the panel for `plot`; -1 (or a tap on the sea) closes it.
func select_plot(plot: int) -> void:
	if plot != selected_plot:
		build_panel.scroll.scroll_vertical = 0
	selected_plot = plot
	_cosmetics_open = false
	_message = ""
	_rebuild()


## Opens the flags and sails panel.
func show_cosmetics() -> void:
	selected_plot = -1
	_cosmetics_open = true
	_message = ""
	build_panel.scroll.scroll_vertical = 0
	_rebuild()


## Shows the "While you were away" box; null does nothing.
func show_away(away: HarbourAway) -> void:
	away_panel.show_summary(away)


## Builds finish and show on the view whether or not the panel is open.
func _process(delta: float) -> void:
	_since_refresh += delta
	if state == null or _since_refresh < REFRESH_SECONDS:
		return
	_since_refresh = 0.0
	# Not while a button is held: rebuilding frees the button and drops the click.
	if (selected_plot >= 0 or _cosmetics_open) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_advance()
	else:
		_rebuild()


## Brings the state and the view up to the clock; returns the time used.
func _advance() -> int:
	var now: int = clock.call()
	state.advance(now)
	view.refresh()
	return now


func _rebuild() -> void:
	if state == null:
		return
	var now: int = _advance()
	var info: Dictionary = {}
	if _cosmetics_open:
		info = HarbourPanelState.for_cosmetics(state)
	elif selected_plot >= 0:
		info = HarbourPanelState.for_plot(state, selected_plot, now)
	build_panel.visible = not info.is_empty()
	if build_panel.visible:
		build_panel.show_info(info, _message)


func _build(id: String) -> void:
	var code: String = HarbourRules.build(state, BuildCommand.make(id, selected_plot, clock.call()))
	_message = "" if code == HarbourRules.OK else HarbourPanelState.error_text(code)
	if code == HarbourRules.OK:
		changed.emit()
	_rebuild()


func _collect(id: String) -> void:
	var code: String = HarbourRules.collect(state, CollectCommand.make(id, clock.call()))
	_message = "" if code == HarbourRules.OK else HarbourPanelState.error_text(code)
	if code == HarbourRules.OK:
		changed.emit()
	_rebuild()


## Buys, selects or places a cosmetic; `plot` is the decoration plot for statues.
func _cosmetic(action: String, id: String, plot: int) -> void:
	var now: int = clock.call()
	var code: String
	if action == CosmeticLook.ACT_BUY:
		code = CosmeticRules.buy(state, BuyCosmeticCommand.make(id, now))
	elif CosmeticData.is_kind(id, CosmeticData.FLAG):
		code = CosmeticRules.set_flag(state, SetFlagCommand.make(id, now))
	elif CosmeticData.is_kind(id, CosmeticData.SAIL):
		code = CosmeticRules.set_sail(state, SetSailCommand.make(id, now))
	else:
		code = CosmeticRules.place_statue(state, PlaceStatueCommand.make(id, plot, now))
	_message = "" if code == HarbourRules.OK else HarbourPanelState.error_text(code)
	if code == HarbourRules.OK:
		changed.emit()
	_rebuild()
