class_name StartPanel
extends CanvasLayer
## Debug start panel (the real mode picker is M4): captains, length, seed.

signal start_requested(captain_count: int, minutes: int, seed_value: int)
signal harbour_requested

const CAPTAIN_CHOICES: Array[int] = [3, 4]
const MINUTE_CHOICES: Array[int] = [5, 10, 15]
const MAX_SEED: int = 999_999
const FONT_SIZE: int = 24
const BUTTON_SIZE: Vector2 = Vector2(96.0, 56.0)

var seed_edit: LineEdit
var random_button: Button
var start_button: Button
var harbour_button: Button
var sound_button: Button
var message_label: Label
var captain_buttons: Array[Button] = []
var minute_buttons: Array[Button] = []

var _rng := RandomNumberGenerator.new()
var _audio: AudioDirector


## `audio` is the session's director, muted by the sound button; none gives a private one.
func _init(audio: AudioDirector = null) -> void:
	_audio = audio if audio != null else AudioDirector.new()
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
	box.add_child(_choice_row("Captains", CAPTAIN_CHOICES, captain_buttons, 1))
	box.add_child(_choice_row("Minutes", MINUTE_CHOICES, minute_buttons, 0))
	box.add_child(_seed_row())
	message_label = _label("")
	message_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.5))
	box.add_child(message_label)
	start_button = _button("Start", Vector2(240.0, 64.0))
	style_green(start_button)
	start_button.pressed.connect(_on_start_pressed)
	box.add_child(start_button)
	harbour_button = _button("Harbour", Vector2(240.0, 56.0))
	style_blue(harbour_button)
	harbour_button.pressed.connect(harbour_requested.emit)
	box.add_child(harbour_button)
	sound_button = _button(_sound_text(), Vector2(240.0, 56.0))
	style_blue(sound_button)
	sound_button.pressed.connect(_on_sound_pressed)
	box.add_child(sound_button)
	_randomise_seed()


func _sound_text() -> String:
	return "Sound: Off" if _audio.muted else "Sound: On"


func _on_sound_pressed() -> void:
	_audio.muted = not _audio.muted
	sound_button.text = _sound_text()


func selected_captains() -> int:
	return CAPTAIN_CHOICES[_pressed_index(captain_buttons)]


func selected_minutes() -> int:
	return MINUTE_CHOICES[_pressed_index(minute_buttons)]


## The seed typed in the field: only digits, 0 to MAX_SEED. -1 if it is not.
## Checks the length first, so a huge entry never reaches int().
static func parse_seed(text: String) -> int:
	var clean: String = text.strip_edges()
	if clean.is_empty() or clean.length() > str(MAX_SEED).length() or not clean.is_valid_int():
		return -1
	for i: int in clean.length():
		if clean[i] < "0" or clean[i] > "9":
			return -1
	var value: int = int(clean)
	return value if value <= MAX_SEED else -1


func show_error(text: String) -> void:
	message_label.text = text


## Starts only with a valid seed; otherwise says what is wrong and keeps the
## panel. The seed played is always the one shown in the field.
func _on_start_pressed() -> void:
	var seed_number: int = parse_seed(seed_edit.text)
	if seed_number < 0:
		message_label.text = "The seed must be a whole number from 0 to %d." % MAX_SEED
		return
	message_label.text = ""
	seed_edit.text = str(seed_number)
	start_requested.emit(selected_captains(), selected_minutes(), seed_number)


func _randomise_seed() -> void:
	seed_edit.text = str(_rng.randi_range(0, MAX_SEED))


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
	var field := StyleBoxFlat.new()
	field.bg_color = Color.WHITE
	field.set_border_width_all(3)
	field.border_color = Color(0.1, 0.2, 0.35)
	field.set_corner_radius_all(6)
	field.set_content_margin_all(8)
	seed_edit.add_theme_stylebox_override("normal", field)
	seed_edit.add_theme_stylebox_override("focus", field)
	seed_edit.add_theme_color_override("font_color", Color(0.05, 0.1, 0.2))
	seed_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	row.add_child(seed_edit)
	random_button = _button("Random", Vector2(160.0, 56.0))
	style_blue(random_button)
	random_button.pressed.connect(_randomise_seed)
	row.add_child(random_button)
	return row


func _choice_row(title: String, choices: Array[int], into: Array[Button],
		default_index: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_label(title, 140.0))
	var group := ButtonGroup.new()
	for i: int in choices.size():
		var button: Button = _button(str(choices[i]), BUTTON_SIZE)
		button.toggle_mode = true
		_style_choice(button)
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


## Unselected: dark; selected: bright gold fill, dark text, thick white border.
func _style_choice(button: Button) -> void:
	_style_button(button, Color(0.12, 0.2, 0.32), Color.WHITE, Color(0.5, 0.6, 0.7))
	var on: StyleBoxFlat = _box(Color(1.0, 0.82, 0.25), Color.WHITE, 6)
	for state: String in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, on)
	button.add_theme_color_override("font_pressed_color", Color(0.1, 0.07, 0.0))
	button.add_theme_color_override("font_hover_pressed_color", Color(0.1, 0.07, 0.0))


static func _style_button(button: Button, fill: Color, text: Color, border: Color) -> void:
	var box: StyleBoxFlat = _box(fill, border, 3)
	for state: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, box)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", text)
	button.add_theme_color_override("font_hover_color", text)
	button.add_theme_color_override("font_pressed_color", text)


static func _box(fill: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_border_width_all(border_width)
	box.border_color = border
	box.set_corner_radius_all(8)
	return box


## The blue secondary button look, shared with the end overlay.
static func style_blue(button: Button) -> void:
	_style_button(button, Color(0.2, 0.45, 0.75), Color.WHITE, Color(0.75, 0.88, 1.0))


## The green "go" button look, shared with the end overlay.
static func style_green(button: Button) -> void:
	_style_button(button, Color(0.18, 0.62, 0.28), Color.WHITE, Color(0.1, 0.35, 0.15))
