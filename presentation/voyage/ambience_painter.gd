class_name AmbiencePainter
extends RefCounted
## Shared drawing of gulls and cloud shadows, used by the voyage and the harbour.

const CLOUD_COLOR: Color = Color(0.05, 0.12, 0.2, 0.09)
const GULL_COLOR: Color = Color(1, 1, 1, 0.95)
const GULL_SHADOW: Color = Color(0, 0.1, 0.2, 0.18)
const CLOUD_SEGMENTS: int = 20

static var _unit_circle: PackedVector2Array = PackedVector2Array()


## One cloud shadow: a cached unit circle, moved and stretched by the draw transform.
static func paint_cloud(canvas: CanvasItem, center: Vector2, radius: Vector2, color: Color = CLOUD_COLOR) -> void:
	if _unit_circle.is_empty():
		for k in CLOUD_SEGMENTS:
			_unit_circle.append(Vector2.from_angle(TAU * float(k) / float(CLOUD_SEGMENTS)))
	canvas.draw_set_transform(center, 0.0, radius)
	canvas.draw_colored_polygon(_unit_circle, color)
	canvas.draw_set_transform(Vector2.ZERO)


## `orbit_scale` shrinks or grows the orbit around the anchor, for smaller scenes.
static func paint_gull(canvas: CanvasItem, anchor: Vector2, index: int, t: float, seed_value: int, orbit_scale: float = 1.0) -> void:
	var p: Vector2 = anchor + (AmbienceMotion.gull_position(anchor, index, t, seed_value) - anchor) * orbit_scale
	var heading: float = AmbienceMotion.gull_heading(anchor, index, t, seed_value)
	var flap: float = AmbienceMotion.gull_flap(index, t, seed_value)
	var side: Vector2 = Vector2.from_angle(heading + PI * 0.5)
	var back: Vector2 = -Vector2.from_angle(heading)
	var tip: float = 9.0 + flap * 3.0
	var droop: float = 4.0 - flap * 4.0
	var shadow_at: Vector2 = p + Vector2(0, 16)
	canvas.draw_line(shadow_at - side * 8.0, shadow_at + side * 8.0, GULL_SHADOW, 2.0)
	canvas.draw_line(p, p + side * tip + back * droop, GULL_COLOR, 2.5)
	canvas.draw_line(p, p - side * tip + back * droop, GULL_COLOR, 2.5)
