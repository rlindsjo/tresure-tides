class_name EndOverlay
extends CanvasLayer
## Minimal results when the voyage ends (the real end screen is M4): per
## captain the banked value, bonus, total and place, and a "New voyage" button.

signal new_voyage_requested

const SLOT_NAMES: Array[String] = ["Red", "Blue", "Green", "Yellow"]
const FONT_SIZE: int = 24

var new_voyage_button: Button
var row_texts: Array[String] = []


## `slots` maps captain id -> slot, for the names and colours.
func setup(result: VoyageResult, slots: Dictionary) -> void:
	layer = 15
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.1, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	var title := _label("Voyage over", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var rows: Array[Dictionary] = result.rows.duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["place"] < b["place"] or (a["place"] == b["place"] and a["captain_id"] < b["captain_id"]))
	for row: Dictionary in rows:
		var slot: int = slots.get(row["captain_id"], 0)
		var text: String = row_text(row, slot)
		row_texts.append(text)
		var label: Label = _label(text, FONT_SIZE)
		label.add_theme_color_override("font_color", ViewConstants.slot_color(slot).lightened(0.35))
		box.add_child(label)
	new_voyage_button = Button.new()
	new_voyage_button.text = "New voyage"
	new_voyage_button.custom_minimum_size = Vector2(240.0, 64.0)
	new_voyage_button.add_theme_font_size_override("font_size", FONT_SIZE)
	new_voyage_button.pressed.connect(func() -> void: new_voyage_requested.emit())
	box.add_child(new_voyage_button)


## "1.  Red   banked 20 + bonus 10 = 30" (gold, wood and fish count 1 each).
static func row_text(row: Dictionary, slot: int) -> String:
	return "%d.  %s   banked %d + bonus %d = %d" % [row["place"],
		SLOT_NAMES[posmod(slot, SLOT_NAMES.size())], row["value"], row["bonus"], row["total"]]


func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 4)
	return label
