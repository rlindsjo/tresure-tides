class_name HarbourBuildPanel
extends PanelContainer
## The panel for one plot: a fixed title, a scrolling middle and a fixed Close
## button. It shows a HarbourPanelState.for_plot() Dictionary and reports button
## presses; it never touches the harbour state. The nodes around the middle are
## kept across show_info() calls, so the scroll position survives a refresh.

signal build_requested(id: String)
signal collect_requested(id: String)
## action is CosmeticLook.ACT_BUY or ACT_SELECT; plot is -1 for flags and sails.
signal cosmetic_requested(action: String, id: String, plot: int)
signal close_requested

const TOP: float = 150.0
const WIDTH: float = 360.0
## Wrap width of the texts and buttons; leaves room for the scroll bar.
const TEXT_WIDTH: float = 320.0
## Finger jitter (px) below which a touch on a button is a tap, not a scroll.
const SCROLL_DEADZONE: int = 12

var scroll: ScrollContainer
var close_button: Button

var _title: Label
var _content: VBoxContainer
var _message: Label


func _init() -> void:
	add_theme_stylebox_override("panel", PanelStyle.make())
	position = Vector2(PanelStyle.SCREEN_MARGIN, TOP)
	custom_minimum_size = Vector2(WIDTH, 0.0)
	var root := VBoxContainer.new()
	add_child(root)
	_title = _make_label("", 20)
	root.add_child(_title)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = SCROLL_DEADZONE
	root.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.minimum_size_changed.connect(fit)
	scroll.add_child(_content)
	_message = _make_label("", 16)
	root.add_child(_message)
	close_button = HarbourButton.make("Close")
	close_button.pressed.connect(close_requested.emit)
	root.add_child(close_button)


func _ready() -> void:
	get_viewport().size_changed.connect(fit)


func show_info(info: Dictionary, message: String) -> void:
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_title.text = info["title"]
	_message.text = message
	_message.visible = message != ""
	match info["kind"]:
		HarbourPanelState.KIND_DECOR:
			_cosmetic_rows(info["rows"], info["plot"])
		HarbourPanelState.KIND_COSMETICS:
			_label("Flags", 18)
			_cosmetic_rows(info["flags"], -1)
			_label("Sails", 18)
			_cosmetic_rows(info["sails"], -1)
		HarbourPanelState.KIND_EMPTY:
			for option: Dictionary in info["options"]:
				_build_option(option, true)
		_:
			_building_section(info)
	fit()


## Gives the middle the height of its content, up to the bottom screen margin.
func fit() -> void:
	if not is_inside_tree():
		return
	var chrome: float = get_combined_minimum_size().y - scroll.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = HarbourLayout.scroll_height(
			_content.get_combined_minimum_size().y, get_viewport_rect().size.y, TOP, chrome)
	reset_size()


## One button per CosmeticLook row; `plot` is the decoration plot for statues.
func _cosmetic_rows(rows: Array, plot: int) -> void:
	for row: Dictionary in rows:
		_button("%s: %s" % [row["name"], row["text"]], row["enabled"],
				cosmetic_requested.emit.bind(row["action"], row["id"], plot))


func _building_section(info: Dictionary) -> void:
	_label(info["effect"])
	var collect: Dictionary = info["collect"]
	if collect["resource"] != "":
		_label("Stored: %d / %d %s" % [collect["stored"], collect["cap"], collect["resource"]])
		var text: String = collect["label"] if collect["available"] else "Nothing to collect"
		_button(text, collect["available"], collect_requested.emit.bind(info["id"]))
	match info["status"]:
		HarbourPanelState.STATUS_BUSY:
			var bar := ProgressBar.new()
			bar.min_value = 0.0
			bar.max_value = 1.0
			bar.value = info["progress"]
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(0.0, 16.0)
			bar.mouse_filter = Control.MOUSE_FILTER_PASS
			_content.add_child(bar)
			var next: Dictionary = info["next"]
			_label("%s Lv %d ready in %s" % [next["name"], next["level"], info["remaining_text"]])
		HarbourPanelState.STATUS_MAX:
			_label("Fully upgraded")
		_:
			_build_option(info["next"], false)


func _build_option(option: Dictionary, first: bool) -> void:
	var verb: String = "Build" if first else "Upgrade to Lv %d" % option["level"]
	_label("%s: %s" % [option["name"], option["effect"]], 14)
	_button("%s (%s, %s)" % [verb, option["cost_text"], option["time_text"]],
			option["affordable"], build_requested.emit.bind(option["id"]))


## PASS lets a touch drag that starts on a button scroll the list.
func _button(text: String, enabled: bool, action: Callable) -> void:
	var button: Button = HarbourButton.make(text)
	button.custom_minimum_size.x = TEXT_WIDTH
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.disabled = not enabled
	button.pressed.connect(action)
	_content.add_child(button)


func _label(text: String, font_size: int = 16) -> void:
	_content.add_child(_make_label(text, font_size))


static func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = TEXT_WIDTH
	label.add_theme_font_size_override("font_size", font_size)
	return label
