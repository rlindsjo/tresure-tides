extends Node2D
## Minimal scene for tools/capture.sh: sea-blue background, a label and a moving
## square, so captured frames visibly differ and time can be seen to advance.

const SEA_COLOR := Color(0.12, 0.38, 0.62)
const LABEL_TEXT := "Treasure Tides — capture test"

var _frame: int = 0


func _ready() -> void:
	RenderingServer.set_default_clear_color(SEA_COLOR)


func _process(_delta: float) -> void:
	_frame += 1
	queue_redraw()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(40, 60), LABEL_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 32)
	draw_string(font, Vector2(40, 100), "frame %d" % _frame, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
	var x: float = 40.0 + float(_frame) * 40.0
	draw_rect(Rect2(x, 300.0, 80.0, 80.0), Color(0.95, 0.8, 0.3))
