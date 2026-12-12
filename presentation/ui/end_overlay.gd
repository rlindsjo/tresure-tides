class_name EndOverlay
extends CanvasLayer
## Minimal results when the voyage ends (the real end screen is M4): per
## captain the place, banked value, bonus and total in aligned columns, the
## player's row highlighted as "You", what was added to the harbour, and "New
## voyage" and "Harbour" buttons.

signal new_voyage_requested
signal harbour_requested

const SLOT_NAMES: Array[String] = ["Red", "Blue", "Green", "Yellow"]
const FONT_SIZE: int = 24
const COLUMN_WIDTHS: Array[float] = [80.0, 170.0, 100.0, 200.0, 150.0, 100.0, 100.0]
const HEADERS: Array[String] = ["Place", "Captain", "Banked", "Gold/Wood/Fish", "Bonus", "Total", "At sea"]

var new_voyage_button: Button
var harbour_button: Button
## Null when there was nothing to credit.
var credit_label: Label
## One entry per displayed row: [place, name, banked, gold/wood/fish, bonus, total, at sea].
var row_cells: Array[Array] = []


## `slots` maps captain id -> slot (names, colours); `player_id` is the viewer;
## `credit` is what the harbour got (see credit_text), empty for no line.
func setup(result: VoyageResult, slots: Dictionary, player_id: int, mode_name: String = "",
		credit: Dictionary = {}) -> void:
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
	var title := _label(title_for(mode_name), 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var rows_box := VBoxContainer.new()
	rows_box.add_theme_constant_override("separation", 4)
	box.add_child(rows_box)
	rows_box.add_child(_row_panel(HEADERS, Color(0.75, 0.85, 1.0), false, false))
	for row: Dictionary in ordered_rows(result):
		var slot: int = slots.get(row["captain_id"], 0)
		var is_player: bool = row["captain_id"] == player_id
		var cells: Array[String] = cells_for(row, slot, is_player)
		row_cells.append(cells)
		var colour: Color = ViewConstants.slot_color(slot).lightened(0.35)
		rows_box.add_child(_row_panel(cells, colour, is_player, is_player))
	if not credit.is_empty():
		credit_label = _label(credit_text(credit), FONT_SIZE)
		credit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(credit_label)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	box.add_child(buttons)
	new_voyage_button = _button("New voyage")
	StartPanel.style_green(new_voyage_button)
	new_voyage_button.pressed.connect(func() -> void: new_voyage_requested.emit())
	buttons.add_child(new_voyage_button)
	harbour_button = _button("Harbour")
	StartPanel.style_blue(harbour_button)
	harbour_button.pressed.connect(func() -> void: harbour_requested.emit())
	buttons.add_child(harbour_button)


## The harbour line for `credit`: {gold, wood, fish, saved, fed, crew_ate,
## crew_cost}; "" for an empty one.
static func credit_text(credit: Dictionary) -> String:
	if credit.is_empty():
		return ""
	var text: String = "Added to the harbour: +%d gold, +%d wood, +%d fish" % [
		credit["gold"], credit["wood"], credit["fish"]]
	if int(credit["crew_cost"]) > 0:
		if credit["fed"]:
			text += " (crew ate %d fish)" % credit["crew_ate"]
		else:
			text += " (no fish to feed the crew: no tavern perks)"
	if not credit["saved"]:
		text += "\nNot saved!"
	return text


## Rows by place, ties by captain id.
static func ordered_rows(result: VoyageResult) -> Array[Dictionary]:
	var rows: Array[Dictionary] = result.rows.duplicate()
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["place"] != b["place"]:
			return a["place"] < b["place"]
		return a["captain_id"] < b["captain_id"])
	return rows


## "Voyage over", with the mode name ("Sprint over") when there is one.
static func title_for(mode_name: String) -> String:
	return "Voyage over" if mode_name.is_empty() else "%s voyage over" % mode_name


## [place, name, banked value, gold/wood/fish, bonus with percent, total, left at sea];
## the player is called "You" like in the HUD. Tied captains show the same place number.
static func cells_for(row: Dictionary, slot: int, is_player: bool) -> Array[String]:
	var who: String = SLOT_NAMES[posmod(slot, SLOT_NAMES.size())]
	if is_player:
		who = "You (%s)" % who
	var bonus: String = "+%d" % row["bonus"]
	if int(row["bonus_percent"]) > 0:
		bonus += " (%d%%)" % row["bonus_percent"]
	return [str(row["place"]), who, str(row["value"]),
		"%d/%d/%d" % [row["gold"], row["wood"], row["fish"]], bonus, str(row["total"]),
		str(row["unbanked"])]


## One row: fixed-width cells so the columns line up; the player's row is bold
## in its own colour on a light band.
func _row_panel(cells: Array, colour: Color, bold: bool, band: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 1.0, 1.0, 0.22) if band else Color(0, 0, 0, 0)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", style)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 0)
	panel.add_child(line)
	for i: int in cells.size():
		var label: Label = _label(str(cells[i]), FONT_SIZE)
		label.custom_minimum_size = Vector2(COLUMN_WIDTHS[i], 0.0)
		if i == cells.size() - 1:
			label.modulate = Color(1, 1, 1, 0.6)  # "left at sea" is muted
		label.add_theme_color_override("font_color", colour)
		if bold:
			var font := FontVariation.new()
			font.base_font = ThemeDB.fallback_font
			font.variation_embolden = 0.9
			label.add_theme_font_override("font", font)
		line.add_child(label)
	return panel


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(240.0, 64.0)
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	return button


func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 4)
	return label
