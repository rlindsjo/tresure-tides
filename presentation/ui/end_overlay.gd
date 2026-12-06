class_name EndOverlay
extends CanvasLayer
## Minimal results when the voyage ends (the real end screen is M4): per
## captain the place, banked value, bonus and total in aligned columns, the
## player's row highlighted as "You", and a "New voyage" button.

signal new_voyage_requested

const SLOT_NAMES: Array[String] = ["Red", "Blue", "Green", "Yellow"]
const FONT_SIZE: int = 24
const HEADERS: Array[String] = ["Place", "Captain", "Banked", "Bonus", "Total"]

var new_voyage_button: Button
## One entry per displayed row, in order: [place, name, banked, bonus, total] as text.
var row_cells: Array[Array] = []


## `slots` maps captain id -> slot (names, colours); `player_id` is the viewer.
func setup(result: VoyageResult, slots: Dictionary, player_id: int) -> void:
	layer = 15
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.1, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)
	var title := _label("Voyage over", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = HEADERS.size()
	grid.add_theme_constant_override("h_separation", 32)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for header: String in HEADERS:
		var head: Label = _label(header, FONT_SIZE)
		head.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
		grid.add_child(head)
	for row: Dictionary in ordered_rows(result):
		var slot: int = slots.get(row["captain_id"], 0)
		var cells: Array[String] = cells_for(row, slot, row["captain_id"] == player_id)
		row_cells.append(cells)
		var colour: Color = ViewConstants.slot_color(slot).lightened(0.35)
		if row["captain_id"] == player_id:
			colour = Color(1.0, 0.9, 0.4)
		for text: String in cells:
			var label: Label = _label(text, FONT_SIZE)
			label.add_theme_color_override("font_color", colour)
			grid.add_child(label)
	new_voyage_button = Button.new()
	new_voyage_button.text = "New voyage"
	new_voyage_button.custom_minimum_size = Vector2(240.0, 64.0)
	new_voyage_button.add_theme_font_size_override("font_size", FONT_SIZE)
	new_voyage_button.pressed.connect(func() -> void: new_voyage_requested.emit())
	box.add_child(new_voyage_button)


## Rows by place, ties by captain id.
static func ordered_rows(result: VoyageResult) -> Array[Dictionary]:
	var rows: Array[Dictionary] = result.rows.duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["place"] != b["place"]:
			return a["place"] < b["place"]
		return a["captain_id"] < b["captain_id"])
	return rows


## [place, name, banked value, bonus, total]; the player is called "You" like in the HUD.
static func cells_for(row: Dictionary, slot: int, is_player: bool) -> Array[String]:
	var who: String = SLOT_NAMES[posmod(slot, SLOT_NAMES.size())]
	if is_player:
		who = "You (%s)" % who
	return [str(row["place"]), who, str(row["value"]), "+%d" % row["bonus"], str(row["total"])]


func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 4)
	return label
