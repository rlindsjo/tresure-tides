class_name HarbourScreen
extends Node2D
## Interactive harbour: the HarbourView plus a build/upgrade panel. A tap on a
## plot opens the panel (HarbourPanelState decides what it shows); buttons call
## HarbourRules. This is the only harbour code that reads the system clock.

const REFRESH_SECONDS: float = 0.5

var state: HarbourState
var view: HarbourView
var selected_plot: int = -1
## Overridable time source (whole Unix seconds); captures and tests set it.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _layer: CanvasLayer
var _panel: PanelContainer
var _box: VBoxContainer
var _since_refresh: float = 0.0
var _message: String = ""


func setup(harbour: HarbourState) -> void:
	state = harbour
	view = HarbourView.new()
	add_child(view)
	view.setup(state)
	_layer = CanvasLayer.new()
	add_child(_layer)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", PanelStyle.make())
	_panel.position = Vector2(PanelStyle.SCREEN_MARGIN, 150.0)
	_panel.custom_minimum_size = Vector2(320.0, 0.0)
	_panel.visible = false
	_layer.add_child(_panel)
	_box = VBoxContainer.new()
	_panel.add_child(_box)


func _unhandled_input(event: InputEvent) -> void:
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
	selected_plot = plot
	_message = ""
	_rebuild()


func _process(delta: float) -> void:
	_since_refresh += delta
	# Not while a button is held: rebuilding frees the button and drops the click.
	if _since_refresh >= REFRESH_SECONDS and selected_plot >= 0 \
			and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_since_refresh = 0.0
		_rebuild()


func _rebuild() -> void:
	for child: Node in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	if state == null:
		return
	var now: int = clock.call()
	state.advance(now)
	view.refresh()
	_panel.visible = selected_plot >= 0
	if selected_plot < 0:
		return
	var info: Dictionary = HarbourPanelState.for_plot(state, selected_plot, now)
	if info.is_empty():
		_panel.visible = false
		return
	_label(info["title"], 20)
	match info["kind"]:
		HarbourPanelState.KIND_DECOR:
			_label("Statues go here later.")
		HarbourPanelState.KIND_EMPTY:
			for option: Dictionary in info["options"]:
				_build_option(option, true)
		_:
			_building_section(info)
	if _message != "":
		_label(_message)
	var close := Button.new()
	close.text = "Close"
	PanelStyle.style_button(close)
	close.pressed.connect(select_plot.bind(-1))
	_box.add_child(close)


func _building_section(info: Dictionary) -> void:
	_label(info["effect"])
	var collect: Dictionary = info["collect"]
	if collect["resource"] != "":
		_label("Stored: %d / %d %s" % [collect["stored"], collect["cap"], collect["resource"]])
		var btn := Button.new()
		btn.text = collect["label"] if collect["available"] else "Nothing to collect"
		btn.disabled = not collect["available"]
		PanelStyle.style_button(btn)
		btn.pressed.connect(_collect.bind(info["id"]))
		_box.add_child(btn)
	match info["status"]:
		HarbourPanelState.STATUS_BUSY:
			var bar := ProgressBar.new()
			bar.min_value = 0.0
			bar.max_value = 1.0
			bar.value = info["progress"]
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(0.0, 16.0)
			_box.add_child(bar)
			var next: Dictionary = info["next"]
			_label("%s Lv %d ready in %s" % [next["name"], next["level"], info["remaining_text"]])
		HarbourPanelState.STATUS_MAX:
			_label("Fully upgraded")
		_:
			_build_option(info["next"], false)


func _build_option(option: Dictionary, first: bool) -> void:
	var verb: String = "Build" if first else "Upgrade to Lv %d" % option["level"]
	_label("%s: %s" % [option["name"], option["effect"]], 14)
	var btn := Button.new()
	btn.text = "%s (%s, %s)" % [verb, option["cost_text"], option["time_text"]]
	btn.disabled = not option["affordable"]
	PanelStyle.style_button(btn)
	btn.pressed.connect(_build.bind(option["id"]))
	_box.add_child(btn)


func _build(id: String) -> void:
	var code: String = HarbourRules.build(state, BuildCommand.make(id, selected_plot, clock.call()))
	_message = "" if code == HarbourRules.OK else HarbourPanelState.error_text(code)
	_rebuild()


func _collect(id: String) -> void:
	var code: String = HarbourRules.collect(state, CollectCommand.make(id, clock.call()))
	_message = "" if code == HarbourRules.OK else HarbourPanelState.error_text(code)
	_rebuild()


func _label(text: String, font_size: int = 16) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	_box.add_child(l)
