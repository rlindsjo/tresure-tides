class_name DestinationMarker
extends Node2D
## A small ring where each player ship with an order will stop: the end of its
## sail path, or the planned stop of a work order. The selected ship's ring is
## bold and pulses, the others' are faint. Nothing is drawn for a ship that has
## no order or is already there.

const RING_RADIUS_PX: float = 16.0
const PULSE_PX: float = 3.0
const PULSE_SPEED: float = 4.0
const OUTLINE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.9)
const FAINT_ALPHA: float = 0.4

var runner: VoyageRunner


## One marker to draw: the ship it belongs to, its world position in pixels and
## whether that ship is the selected one.
class Marker extends RefCounted:
	var ship_id: int
	var position: Vector2
	var selected: bool

	func _init(new_ship_id: int, new_position: Vector2, new_selected: bool) -> void:
		ship_id = new_ship_id
		position = new_position
		selected = new_selected


func setup(new_runner: VoyageRunner) -> void:
	runner = new_runner


func _process(_delta: float) -> void:
	queue_redraw()


## World pixel position of where `ship` is heading, or null when it has no
## order or is already there. A work order's stop beats the end of its path.
static func destination(ship: Ship) -> Variant:
	var cell: Vector2i = Ship.NO_CELL
	if ship.work != null:
		cell = ship.work.stop
	elif not ship.path.is_empty():
		cell = ship.path[ship.path.size() - 1]
	if cell == Ship.NO_CELL or cell == ship.cell():
		return null
	return (Vector2(cell) + Vector2(0.5, 0.5)) * float(ViewConstants.TILE_PX)


## The markers of `captain_id`'s ships, the selected one last (on top).
static func markers(state: VoyageState, captain_id: int, selected_id: int) -> Array[Marker]:
	var out: Array[Marker] = []
	var chosen: Marker = null
	for ship: Ship in state.ships_of(captain_id):
		var at: Variant = destination(ship)
		if at == null:
			continue
		var marker := Marker.new(ship.id, at, ship.id == selected_id)
		if marker.selected:
			chosen = marker
		else:
			out.append(marker)
	if chosen != null:
		out.append(chosen)
	return out


func _draw() -> void:
	if runner == null:
		return
	var state: VoyageState = runner.voyage.get_state()
	var pulse: float = sin(float(Time.get_ticks_msec()) / 1000.0 * PULSE_SPEED) * PULSE_PX
	for marker: Marker in markers(state, runner.player_captain_id, runner.selection.selected_id):
		var captain: Captain = state.get_captain(runner.player_captain_id)
		var color: Color = ViewConstants.slot_color(captain.slot if captain != null else 0)
		var outline: Color = OUTLINE_COLOR
		var radius: float = RING_RADIUS_PX
		var width: float = 4.0
		if marker.selected:
			radius += pulse
		else:
			color.a = FAINT_ALPHA
			outline.a *= FAINT_ALPHA
			width = 3.0
		draw_arc(marker.position, radius, 0.0, TAU, 32, outline, width + 3.0, true)
		draw_arc(marker.position, radius, 0.0, TAU, 32, color, width, true)
		draw_circle(marker.position, 3.0, color)
