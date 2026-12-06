class_name VoyageHud
extends CanvasLayer
## The voyage HUD: timer, player cargo and purse, banked totals, live ranking,
## recentre and "New voyage" buttons, the minimap and the toasts. Built in code.
##
## T7's main scene calls setup(runner, view) once the view is set up, and
## connects new_voyage_requested. Landscape 1280 x 720; touch targets >= 48 px.

signal new_voyage_requested

const MARGIN: float = 12.0
const BUTTON_SIZE: Vector2 = Vector2(176.0, 64.0)
## Pixels the overview keeps free (top, bottom): the ranking panel, and the
## status panel and minimap, each with its margin.
const OVERVIEW_INSET: Vector2 = Vector2(172.0, 160.0)
const ICON_SIZE: float = 40.0
const PANEL_COLOR: Color = Color(0.04, 0.07, 0.14, 0.72)
const FONT_SIZE: int = 22

var runner: VoyageRunner
var view: VoyageView
var minimap: Minimap
var toasts: ToastLayer
var recentre_button: Button
var new_voyage_button: Button

var _art := VoyageArt.new()
var _timer_panel: PanelContainer
var _status_panel: PanelContainer
var _timer_label: Label
var _purse_label: Label
var _banked_label: Label
var _cargo_row: HBoxContainer
var _ranking_box: VBoxContainer
var _cargo_shown: Array[String] = []
var _ranking_shown: Array[Dictionary] = []


func setup(new_runner: VoyageRunner, new_view: VoyageView) -> void:
	runner = new_runner
	view = new_view
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_timer(root)
	_build_ranking(root)
	_build_status(root)
	_build_buttons(root)
	_build_minimap(root)
	view.camera.overview_inset = OVERVIEW_INSET
	toasts = ToastLayer.new()
	toasts.name = "Toasts"
	view.add_child(toasts)
	toasts.setup(runner, view.camera)
	runner.ticked.connect(_on_ticked)
	refresh()
	_place_corners()


## Pins each block to its corner now that every one has its content (and so its
## size). The ranking panel is top left by default and needs nothing.
func _place_corners() -> void:
	_pin(_timer_panel, Control.PRESET_CENTER_TOP)
	_pin(_status_panel, Control.PRESET_BOTTOM_LEFT)
	_pin(new_voyage_button, Control.PRESET_TOP_RIGHT)
	_pin(recentre_button, Control.PRESET_CENTER_BOTTOM)
	_pin(minimap, Control.PRESET_BOTTOM_RIGHT)


func _pin(control: Control, preset: Control.LayoutPreset) -> void:
	control.size = control.get_combined_minimum_size()
	control.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_KEEP_SIZE, int(MARGIN))


func _process(_delta: float) -> void:
	if view != null and view.camera != null:
		recentre_button.visible = not view.camera.is_following()


func _on_ticked(_events: Array[GameEvent]) -> void:
	refresh()


## Re-reads the state into every label (runs once per tick).
func refresh() -> void:
	var state: VoyageState = runner.voyage.get_state()
	_timer_label.text = HudFormat.time_text(state.duration_ticks, state.tick)
	var ship: Ship = state.get_ship(runner.player_captain_id)
	var captain: Captain = state.get_captain(runner.player_captain_id)
	if ship != null:
		_purse_label.text = "Gold on board: %d" % ship.purse
		_show_cargo(HudFormat.cargo_slots(ship))
	if captain != null:
		_banked_label.text = "Banked: %s  (total %d)" % [
			HudFormat.amounts_text(captain.banked_gold, captain.banked_wood, captain.banked_fish),
			captain.banked_gold + captain.banked_wood + captain.banked_fish]
	_show_ranking(RankingRows.rows(state))


func _build_timer(root: Control) -> void:
	_timer_panel = _panel(root)
	var panel: PanelContainer = _timer_panel
	_timer_label = _label(36)
	_timer_label.custom_minimum_size = Vector2(110.0, 48.0)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_timer_label)


func _build_ranking(root: Control) -> void:
	var panel: PanelContainer = _panel(root)
	panel.position = Vector2(MARGIN, MARGIN)
	_ranking_box = VBoxContainer.new()
	panel.add_child(_ranking_box)


func _build_status(root: Control) -> void:
	_status_panel = _panel(root)
	var panel: PanelContainer = _status_panel
	var box := VBoxContainer.new()
	panel.add_child(box)
	_cargo_row = HBoxContainer.new()
	_cargo_row.custom_minimum_size.y = ICON_SIZE
	box.add_child(_cargo_row)
	_purse_label = _label(FONT_SIZE)
	box.add_child(_purse_label)
	_banked_label = _label(FONT_SIZE)
	box.add_child(_banked_label)


func _build_buttons(root: Control) -> void:
	new_voyage_button = _button("New voyage")
	new_voyage_button.pressed.connect(func() -> void: new_voyage_requested.emit())
	root.add_child(new_voyage_button)
	recentre_button = _button("Recentre")
	recentre_button.visible = false
	recentre_button.pressed.connect(func() -> void: view.camera.recentre())
	root.add_child(recentre_button)


func _build_minimap(root: Control) -> void:
	minimap = Minimap.new()
	minimap.setup(runner, view.camera)
	root.add_child(minimap)


func _show_cargo(slots: Array[String]) -> void:
	if slots == _cargo_shown:
		return
	_cargo_shown = slots
	for child: Node in _cargo_row.get_children():
		_cargo_row.remove_child(child)
		child.free()
	for slot: String in slots:
		_cargo_row.add_child(_slot_icon(slot))


func _slot_icon(slot: String) -> Control:
	if slot == HudFormat.EMPTY_SLOT:
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2.ONE * ICON_SIZE
		var style := StyleBoxFlat.new()
		style.bg_color = Color(1, 1, 1, 0.12)
		style.set_border_width_all(2)
		style.border_color = Color(1, 1, 1, 0.5)
		style.set_corner_radius_all(4)
		empty.add_theme_stylebox_override("panel", style)
		return empty
	var icon := TextureRect.new()
	icon.texture = _art.crate_texture(slot)
	icon.custom_minimum_size = Vector2.ONE * ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return icon


func _show_ranking(rows: Array[Dictionary]) -> void:
	if rows == _ranking_shown:
		return
	_ranking_shown = rows
	for child: Node in _ranking_box.get_children():
		_ranking_box.remove_child(child)
		child.free()
	for row: Dictionary in rows:
		var line := HBoxContainer.new()
		var swatch := ColorRect.new()
		swatch.color = row["color"]
		swatch.custom_minimum_size = Vector2(22.0, 22.0)
		var holder := CenterContainer.new()
		holder.add_child(swatch)
		line.add_child(holder)
		var who: String = "You" if row["captain_id"] == runner.player_captain_id else "Rival"
		var label: Label = _label(FONT_SIZE)
		label.text = " %d.  %s  %d" % [row["place"], who, row["value"]]
		line.add_child(label)
		_ranking_box.add_child(line)


func _panel(root: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(8)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)
	return panel


func _label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 4)
	return label


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	return button
