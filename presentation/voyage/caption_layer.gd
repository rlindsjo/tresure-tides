class_name CaptionLayer
extends Node2D
## Draws the short captions above the player's ships: "Ahoy!" when a ship is
## picked, "Aye aye!" when it takes an order, a
## short complaint when its work order is cancelled. Constant size on screen at any zoom.

const FONT_SIZE: int = 22
const OUTLINE_SIZE: int = 7
const TEXT_COLOR: Color = Color(1.0, 0.97, 0.85)
const OUTLINE_COLOR: Color = Color(0.1, 0.07, 0.03)
## Baseline above the ship's centre, in world pixels (clears ring and progress bar).
const RISE_PX: float = 60.0

var planner := CaptionPlanner.new()
var runner: VoyageRunner
var camera: VoyageCamera


func bind(new_runner: VoyageRunner, new_camera: VoyageCamera, input: VoyageInput) -> void:
	runner = new_runner
	camera = new_camera
	z_index = ViewConstants.Z_CAPTIONS
	runner.selection.picked.connect(_on_ship_picked)
	input.order_given.connect(_on_order_given)
	runner.ticked.connect(_on_ticked)


func _on_ship_picked(ship_id: int) -> void:
	planner.say(ship_id, CaptionPlanner.AHOY)


func _on_ticked(events: Array[GameEvent]) -> void:
	for e: GameEvent in events:
		var said: Array = CaptionPlanner.for_work_cancelled(e, runner.player_captain_id)
		if not said.is_empty():
			planner.say(said[0], said[1])


func _on_order_given() -> void:
	planner.say(runner.selection.selected_id, CaptionPlanner.AYE_AYE)


func _process(delta: float) -> void:
	var had_captions: bool = not planner.ship_ids().is_empty()
	planner.advance(delta)
	var state: VoyageState = runner.voyage.get_state()
	for ship_id: int in planner.ship_ids():
		if state.get_ship(ship_id) == null:
			planner.remove(ship_id)
	# Also on the frame the last caption ends, to clear it.
	if had_captions:
		queue_redraw()


func _draw() -> void:
	if runner == null:
		return
	var font: Font = ThemeDB.fallback_font
	for ship_id: int in planner.ship_ids():
		var text: String = planner.text_for(ship_id)
		var alpha: float = planner.alpha_for(ship_id)
		var anchor: Vector2 = runner.smoothed_position(ship_id) * float(ViewConstants.TILE_PX) \
			- Vector2(0.0, RISE_PX)
		draw_set_transform(anchor, 0.0, Vector2.ONE / camera.zoom.x)
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var at: Vector2 = Vector2(-width * 0.5, 0.0)
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
			OUTLINE_SIZE, Color(OUTLINE_COLOR, alpha))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
			Color(TEXT_COLOR, alpha))
	draw_set_transform(Vector2.ZERO)
