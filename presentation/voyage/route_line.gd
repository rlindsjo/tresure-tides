class_name RouteLine
extends Node2D
## Dotted lines along the rest of each player ship's path: the selected ship's
## bold, the others thin and faint.

const DOT_SPACING_PX: float = 18.0
const DOT_RADIUS_PX: float = 4.0
const DOT_COLOR: Color = Color(1.0, 1.0, 1.0, 0.9)
const OUTLINE_COLOR: Color = Color(0.1, 0.15, 0.3, 0.6)
## The player's other ships: smaller and fainter.
const THIN_DOT_RADIUS_PX: float = 2.5
const THIN_DOT_COLOR: Color = Color(1.0, 1.0, 1.0, 0.45)
const THIN_OUTLINE_COLOR: Color = Color(0.1, 0.15, 0.3, 0.25)

var runner: VoyageRunner


func setup(new_runner: VoyageRunner) -> void:
	runner = new_runner


func _process(_delta: float) -> void:
	queue_redraw()


## The points of ship `ship_id`'s route in world pixels (ship first); empty if no path.
func route_points(ship_id: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if runner == null:
		return out
	var ship: Ship = runner.voyage.get_state().get_ship(ship_id)
	if ship == null or ship.path.is_empty():
		return out
	var tile: float = float(ViewConstants.TILE_PX)
	out.append(runner.smoothed_position(ship_id) * tile)
	for cell: Vector2i in ship.path:
		out.append((Vector2(cell) + Vector2(0.5, 0.5)) * tile)
	return out


## Ids of the player's ships whose route is drawn: the selected one last (on top).
func route_ship_ids() -> Array[int]:
	var ids: Array[int] = []
	for ship: Ship in runner.voyage.get_state().ships_of(runner.player_captain_id):
		if ship.id != runner.selection.selected_id:
			ids.append(ship.id)
	if runner.selection.selected_id >= 0:
		ids.append(runner.selection.selected_id)
	return ids


func _draw() -> void:
	for id: int in route_ship_ids():
		_draw_route(route_points(id), id == runner.selection.selected_id)


func _draw_route(points: PackedVector2Array, bold: bool) -> void:
	if points.size() < 2:
		return
	var radius: float = DOT_RADIUS_PX if bold else THIN_DOT_RADIUS_PX
	var fill: Color = DOT_COLOR if bold else THIN_DOT_COLOR
	var outline: Color = OUTLINE_COLOR if bold else THIN_OUTLINE_COLOR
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
			draw_circle(p, radius + 1.5, outline)
			draw_circle(p, radius, fill)
			d += DOT_SPACING_PX
		carry = length - (d - DOT_SPACING_PX)
