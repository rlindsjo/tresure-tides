class_name ToastLayer
extends Node2D
## Short floating texts at world positions, for the player's own events. Sits
## in the voyage view (world space); each toast is scaled against the camera
## zoom so text stays the same size on screen, rises a little, holds, then fades out (about 1.5 s in all).

const LIFETIME: float = 1.5
const RISE_PX: float = 56.0
const STAGGER_PX: float = 26.0
const FONT_SIZE: int = 22

var runner: VoyageRunner
var camera: VoyageCamera
var planner := ToastPlanner.new()


func setup(new_runner: VoyageRunner, new_camera: VoyageCamera) -> void:
	runner = new_runner
	camera = new_camera
	planner.debug_text = OS.is_debug_build()
	z_index = ViewConstants.Z_KNOWN_TREASURE + 10
	runner.ticked.connect(_on_ticked)


func _on_ticked(events: Array[GameEvent]) -> void:
	var toasts: Array[Dictionary] = planner.plan(runner.voyage.get_state(), events,
			runner.player_captain_id)
	for i: int in toasts.size():
		show_toast(toasts[i]["text"], toasts[i]["tile"], i)


## A toast at a position in tile units; `index` stacks several upward.
func show_toast(text: String, tile: Vector2, index: int = 0) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.5))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	var zoom: float = camera.zoom.x if camera != null else 1.0
	label.scale = Vector2.ONE / zoom
	var start: Vector2 = tile * float(ViewConstants.TILE_PX) \
			- Vector2(label.get_combined_minimum_size().x * 0.5, 40.0 + STAGGER_PX * index) / zoom
	label.position = start
	var tween: Tween = label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", start.y - RISE_PX / zoom, LIFETIME)
	tween.tween_property(label, "modulate:a", 0.0, LIFETIME * 0.6).set_delay(LIFETIME * 0.4)
	tween.chain().tween_callback(label.queue_free)
	return label
