class_name StartPanel
extends CanvasLayer
## Debug start panel (the real mode picker is M4): captains, length, seed.

signal start_requested(captain_count: int, minutes: int, seed_value: int)

const CAPTAIN_CHOICES: Array[int] = [3, 4]
const MINUTE_CHOICES: Array[int] = [5, 10, 15]
const MAX_SEED: int = 999_999
const FONT_SIZE: int = 24
const BUTTON_SIZE: Vector2 = Vector2(96.0, 56.0)

var seed_edit: LineEdit
var random_button: Button
var start_button: Button
var message_label: Label
var captain_buttons: Array[Button] = []
var minute_buttons: Array[Button] = []

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	layer = 20
	_rng.randomize()
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.08, 0.28, 0.46)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)
	box.add_child(_title("Treasure Tides"))
	box.add_child(_title("Debug start", 22))
	box.add_child(_choice_row("Captains", CAPTAIN_CHOICES, captain_buttons, 1, ""))
	box.add_child(_choice_row("Minutes", MINUTE_CHOICES, minute_buttons, 0, ""))
	box.add_child(_seed_row())
	message_label = _label("")
	message_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.5))
	box.add_child(message_label)
	start_button = _button("Start", Vector2(240.0, 64.0))
	start_button.pressed.connect(_on_start_pressed)
	box.add_child(start_button)
	_randomise_seed()


func selected_captains() -> int:
	return CAPTAIN_CHOICES[_pressed_index(captain_buttons)]


func selected_minutes() -> int:
	return MINUTE_CHOICES[_pressed_index(minute_buttons)]


## The seed field as a number; a bad entry falls back to a fresh random seed.
func seed_value() -> int:
	var text: String = seed_edit.text.strip_edges()
	if text.is_valid_int():
		return absi(int(text))
	_randomise_seed()
	return int(seed_edit.text)


func show_error(text: String) -> void:
	message_label.text = text


func _on_start_pressed() -> void:
	message_label.text = ""
	start_requested.emit(selected_captains(), selected_minutes(), seed_value())


func _randomise_seed() -> void:
	seed_edit.text = str(_rng.randi_range(1, MAX_SEED))


func _pressed_index(buttons: Array[Button]) -> int:
	for i: int in buttons.size():
		if buttons[i].button_pressed:
			return i
	return 0


func _seed_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_label("Seed", 140.0))
	seed_edit = LineEdit.new()
	seed_edit.custom_minimum_size = Vector2(220.0, 56.0)
	seed_edit.add_theme_font_size_override("font_size", FONT_SIZE)
	seed_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	row.add_child(seed_edit)
	random_button = _button("Random", Vector2(160.0, 56.0))
	random_button.pressed.connect(_randomise_seed)
	row.add_child(random_button)
	return row


func _choice_row(title: String, choices: Array[int], into: Array[Button],
		default_index: int, _unused: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_label(title, 140.0))
	var group := ButtonGroup.new()
	for i: int in choices.size():
		var button: Button = _button(str(choices[i]), BUTTON_SIZE)
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = i == default_index
		row.add_child(button)
		into.append(button)
	return row


func _title(text: String, size: int = 44) -> Label:
	var label: Label = _label(text)
	label.add_theme_font_size_override("font_size", size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _label(text: String, min_width: float = 0.0) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(min_width, 0.0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	return label


func _button(text: String, size: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = size
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	return button
