class_name RouteLine
extends Node2D
## Dotted line from the player's ship along the rest of its path.

const DOT_SPACING_PX: float = 18.0
const DOT_RADIUS_PX: float = 4.0
const DOT_COLOR: Color = Color(1.0, 1.0, 1.0, 0.9)
const OUTLINE_COLOR: Color = Color(0.1, 0.15, 0.3, 0.6)

var runner: VoyageRunner


func setup(new_runner: VoyageRunner) -> void:
	runner = new_runner


func _process(_delta: float) -> void:
	queue_redraw()


## The points of the route in world pixels (ship first); empty if no path.
func route_points() -> PackedVector2Array:
	var out := PackedVector2Array()
	if runner == null:
		return out
	var ship: Ship = runner.voyage.get_state().first_ship_of(runner.player_captain_id)
	if ship == null or ship.path.is_empty():
		return out
	var tile: float = float(ViewConstants.TILE_PX)
	out.append(runner.smoothed_position(runner.player_captain_id) * tile)
	for cell: Vector2i in ship.path:
		out.append((Vector2(cell) + Vector2(0.5, 0.5)) * tile)
	return out


func _draw() -> void:
	var points: PackedVector2Array = route_points()
	if points.size() < 2:
		return
	var carry: float = 0.0  # distance already travelled since the last dot
	for i: int in range(points.size() - 1):
		var a: Vector2 = points[i]
		var seg: Vector2 = points[i + 1] - a
		var length: float = seg.length()
		if length <= 0.001:
			continue
		var dir: Vector2 = seg / length
		var d: float = DOT_SPACING_PX - carry
		while d <= length:
			var p: Vector2 = a + dir * d
			draw_circle(p, DOT_RADIUS_PX + 1.5, OUTLINE_COLOR)
			draw_circle(p, DOT_RADIUS_PX, DOT_COLOR)
			d += DOT_SPACING_PX
		carry = length - (d - DOT_SPACING_PX)
