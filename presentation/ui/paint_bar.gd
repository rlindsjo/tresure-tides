class_name PaintBar
extends Control
## Paint coverage bar of the selected ship: 0..100 with a step mark at each 25%,
## and a "Drenched" tag while the sails are down.

const SIZE_PX: Vector2 = Vector2(150.0, 14.0)

var coverage: int = 0
var drenched: bool = false


func _init() -> void:
	custom_minimum_size = SIZE_PX
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_values(new_coverage: int, new_drenched: bool) -> void:
	if new_coverage == coverage and new_drenched == drenched:
		return
	coverage = new_coverage
	drenched = new_drenched
	queue_redraw()


## Fractions (0..1) of the step marks inside the bar: 25, 50, 75 percent.
static func step_marks() -> Array[float]:
	return [0.25, 0.5, 0.75]


## Fill colour: from yellow to red as coverage grows, grey while drenched.
static func fill_colour(cov: int, is_drenched: bool) -> Color:
	if is_drenched:
		return Color(0.45, 0.45, 0.5)
	var f: float = clampf(float(cov) / float(SimConstants.PAINT_MAX), 0.0, 1.0)
	return Color("e3b01c").lerp(Color("d9534f"), f)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE_PX), Color(0, 0, 0, 0.6))
	var f: float = clampf(float(coverage) / float(SimConstants.PAINT_MAX), 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE_PX.x * f, SIZE_PX.y)),
			fill_colour(coverage, drenched))
	for mark: float in step_marks():
		draw_line(Vector2(SIZE_PX.x * mark, 0), Vector2(SIZE_PX.x * mark, SIZE_PX.y),
				Color(1, 1, 1, 0.7), 2.0)
	if drenched:
		draw_string(ThemeDB.fallback_font, Vector2(4, SIZE_PX.y - 2), "Drenched",
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color.WHITE)
