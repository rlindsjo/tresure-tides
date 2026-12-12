class_name VoyageHud
extends CanvasLayer
## The voyage HUD: timer, player cargo and purse, banked totals, live ranking,
## recentre and "New voyage" buttons, the minimap and the toasts. Built in code.
##
## T7's main scene calls setup(runner, view) once the view is set up, and
## connects new_voyage_requested. Landscape 1280 x 720; touch targets >= 48 px.

signal new_voyage_requested

const MARGIN: float = PanelStyle.SCREEN_MARGIN
const BUTTON_SIZE: Vector2 = Vector2(176.0, 64.0)
const ICON_SIZE: float = 40.0
const FONT_SIZE: int = 22
const STRIP_BUTTON_SIZE: Vector2 = Vector2(176.0, 68.0)
const BUY_BUTTON_SIZE: Vector2 = Vector2(280.0, 72.0)
## Gap between a buy button and the button below it.
const BUY_GAP: float = 8.0
## Ship classes with a buy button, from the bottom up (the sloop's is nearest
## Recentre; the others show only once the harbour's shipyard unlocks them).
const BUY_CLASSES: Array[String] = [VoyageBonuses.SLOOP, VoyageBonuses.BRIGANTINE,
	VoyageBonuses.GALLEON]

var runner: VoyageRunner
var view: VoyageView
var minimap: Minimap
var toasts: ToastLayer
var recentre_button: Button
var new_voyage_button: Button
## The sloop's buy button.
var buy_button: Button
var brigantine_button: Button
var galleon_button: Button
var strip_box: VBoxContainer
var paint_bar: PaintBar

var _art := VoyageArt.new()
var _timer_panel: PanelContainer
var _status_panel: PanelContainer
var _timer_label: Label
var _purse_label: Label
var _banked_label: Label
var _cargo_row: HBoxContainer
var _ranking_box: VBoxContainer
var _cargo_shown: Array[String] = []
var _strip_shown: Array[Dictionary] = []
var _pressing_strip: bool = false
## Ship class -> buy button, and ship class -> what it shows.
var _buy_buttons: Dictionary = {}
var _buy_shown: Dictionary = {}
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
	toasts = ToastLayer.new()
	toasts.name = "Toasts"
	view.add_child(toasts)
	toasts.setup(runner, view.camera)
	runner.ticked.connect(_on_ticked)
	runner.selection.changed.connect(refresh)
	refresh()
	_place_corners()


## Pins each block to its corner now that every one has its content (and so its
## size). The ranking panel is top left by default and needs nothing.
func _place_corners() -> void:
	_pin(_timer_panel, Control.PRESET_CENTER_TOP)
	_pin(_status_panel, Control.PRESET_BOTTOM_LEFT)
	_pin(new_voyage_button, Control.PRESET_TOP_RIGHT)
	_pin(recentre_button, Control.PRESET_CENTER_BOTTOM)
	_place_buy_buttons()
	_pin(minimap, Control.PRESET_BOTTOM_RIGHT)


## Bottom centre, stacked just above Recentre (which may be hidden; the slot
## stays free). A hidden class keeps its place too.
func _place_buy_buttons() -> void:
	var above: float = BUTTON_SIZE.y + BUY_GAP
	for ship_class: String in BUY_CLASSES:
		var button: Button = _buy_buttons[ship_class]
		_pin(button, Control.PRESET_CENTER_BOTTOM)
		button.position.y -= above
		above += button.size.y + BUY_GAP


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
	var ship: Ship = runner.selected_ship()
	var captain: Captain = state.get_captain(runner.player_captain_id)
	if ship != null:
		_purse_label.text = "Gold on board: %d" % ship.purse
		_show_cargo(HudFormat.cargo_slots(ship))
		paint_bar.set_values(ship.paint_coverage, ship.drenched_ticks > 0)
	if captain != null:
		_banked_label.text = "Banked: %s  (total %d)" % [
			HudFormat.amounts_text(captain.banked_gold, captain.banked_wood, captain.banked_fish),
			captain.banked_gold + captain.banked_wood + captain.banked_fish]
	_show_ranking(RankingRows.rows(state))
	_show_strip(ShipStripRows.rows(state, runner.player_captain_id, runner.selection.selected_id))
	for ship_class: String in BUY_CLASSES:
		_show_buy(ship_class, BuyButtonState.of(state, runner.selection.selected_id, ship_class))


func _build_timer(root: Control) -> void:
	_timer_panel = _panel(root)
	var panel: PanelContainer = _timer_panel
	_timer_label = _label(36)
	_timer_label.custom_minimum_size = Vector2(110.0, 48.0)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(_timer_label)


func _build_ranking(root: Control) -> void:
	var column := VBoxContainer.new()
	column.position = Vector2(MARGIN, MARGIN)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", int(BUY_GAP))
	root.add_child(column)
	var panel: PanelContainer = _panel(column)
	_ranking_box = VBoxContainer.new()
	panel.add_child(_ranking_box)
	var strip_panel: PanelContainer = _panel(column)
	strip_box = VBoxContainer.new()
	strip_panel.add_child(strip_box)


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
	paint_bar = PaintBar.new()
	box.add_child(paint_bar)
	_banked_label = _label(FONT_SIZE)
	box.add_child(_banked_label)


func _build_buttons(root: Control) -> void:
	new_voyage_button = _button("New voyage")
	new_voyage_button.pressed.connect(func() -> void: new_voyage_requested.emit())
	root.add_child(new_voyage_button)
	for ship_class: String in BUY_CLASSES:
		var button: Button = _button(BuyButtonState.text(ship_class))
		button.custom_minimum_size = BUY_BUTTON_SIZE
		button.visible = false
		button.pressed.connect(_on_buy_pressed.bind(ship_class))
		root.add_child(button)
		_buy_buttons[ship_class] = button
	buy_button = _buy_buttons[VoyageBonuses.SLOOP]
	brigantine_button = _buy_buttons[VoyageBonuses.BRIGANTINE]
	galleon_button = _buy_buttons[VoyageBonuses.GALLEON]
	recentre_button = _button("Recentre")
	recentre_button.visible = false
	recentre_button.pressed.connect(func() -> void: view.camera.recentre())
	root.add_child(recentre_button)


func _build_minimap(root: Control) -> void:
	minimap = Minimap.new()
	minimap.setup(runner, view.camera)
	root.add_child(minimap)


## Submits a BuyShipCommand for the selected ship (the sim re-checks the rules).
func _on_buy_pressed(ship_class: String) -> void:
	var cmd := BuyShipCommand.new()
	cmd.ship_id = runner.selection.selected_id
	cmd.ship_class = ship_class
	runner.submit_player(cmd)


func _show_buy(ship_class: String, info: Dictionary) -> void:
	if info == _buy_shown.get(ship_class):
		return
	_buy_shown[ship_class] = info
	var button: Button = _buy_buttons[ship_class]
	button.visible = info["visible"]
	button.disabled = not info["enabled"]
	button.text = info["text"] if info["caption"] == "" else "%s\n%s" % [info["text"], info["caption"]]
	button.size = button.get_combined_minimum_size()
	_place_buy_buttons()


func _show_strip(rows: Array[Dictionary]) -> void:
	if rows == _strip_shown:
		return
	_strip_shown = rows
	for child: Node in strip_box.get_children():
		strip_box.remove_child(child)
		if _pressing_strip:
			child.queue_free()  # the pressed button is still emitting its signal
		else:
			child.free()
	for row: Dictionary in rows:
		strip_box.add_child(_strip_button(row))


func _strip_button(row: Dictionary) -> Button:
	var button := Button.new()
	button.custom_minimum_size = STRIP_BUTTON_SIZE
	PanelStyle.style_button(button)
	if row["selected"]:
		var style: StyleBoxFlat = PanelStyle.make()
		style.bg_color = PanelStyle.FILL.lightened(0.08)
		style.border_color = Color.WHITE
		style.set_border_width_all(4)
		for state_name: String in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state_name, style)
	button.set_meta("ship_id", row["ship_id"])
	button.pressed.connect(_on_strip_pressed.bind(int(row["ship_id"])))
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 10.0
	line.add_theme_constant_override("separation", 6)
	button.add_child(line)
	var icon := TextureRect.new()
	icon.texture = _art.ship_texture(int(row["slot"]))
	icon.custom_minimum_size = Vector2(36.0, 52.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(icon)
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(text)
	var top: Label = _label(20)
	top.text = "%d  %s" % [row["number"], ShipStripRows.cargo_text(row)]
	top.add_theme_color_override("font_color", row["color"].lightened(0.35))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(top)
	var bottom: Label = _label(20)
	bottom.text = "%d gold" % row["purse"]
	if row["drenched"]:
		bottom.text += "  drenched"
	elif row["coverage"] > 0:
		bottom.text += "  %d%%" % row["coverage"]
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(bottom)
	return button


func _on_strip_pressed(ship_id: int) -> void:
	_pressing_strip = true
	runner.selection.select(runner.voyage.get_state(), ship_id)
	_pressing_strip = false
	view.camera.recentre()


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
	icon.texture = _art.log_texture() if slot == "wood" else _art.crate_texture(slot)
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
	panel.add_theme_stylebox_override("panel", PanelStyle.make())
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
	PanelStyle.style_button(button)
	return button
