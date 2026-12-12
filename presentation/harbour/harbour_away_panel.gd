class_name HarbourAwayPanel
extends Control
## The centred "While you were away" box. The dimmed full-screen backing stops
## taps from reaching what is behind until OK is pressed.

const WIDTH: float = 360.0
const DIM: Color = Color(0.0, 0.0, 0.0, 0.45)

var ok_button: Button

var _away: HarbourAway
var _lines: VBoxContainer


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", PanelStyle.make())
	panel.custom_minimum_size.x = WIDTH
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(_label("While you were away", 24))
	_lines = VBoxContainer.new()
	box.add_child(_lines)
	ok_button = HarbourButton.make("OK")
	ok_button.pressed.connect(_dismiss)
	box.add_child(ok_button)


## Null does nothing. A summary still on screen is added to, not replaced.
func show_summary(away: HarbourAway) -> void:
	if away == null:
		return
	if _away == null:
		_away = away
	else:
		_away.merge(away)
	for child: Node in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	for line: String in _away.lines():
		_lines.add_child(_label(line, 18))
	visible = true


func _dismiss() -> void:
	_away = null
	visible = false


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	return label
