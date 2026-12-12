class_name BoatView
extends Node2D
## A small rowing boat drawn beside a working ship (claim, fetch, salvage).
## Child of ShipView, so its position is relative to the ship.

const HULL: Color = Color(0.55, 0.36, 0.18)
const RIM: Color = Color(0.25, 0.15, 0.07)
const OAR: Color = Color(0.85, 0.7, 0.45)

var _runner: VoyageRunner
var _ship_id: int = -1
var _trip: ShoreTrip = null
var _trip_key: Vector3i = Vector3i(-1, -1, -1)


func setup(runner: VoyageRunner, ship_id: int) -> void:
	_runner = runner
	_ship_id = ship_id
	z_index = 1
	visible = false


func _process(_delta: float) -> void:
	var state: VoyageState = _runner.voyage.get_state()
	var ship: Ship = state.get_ship(_ship_id)
	if ship != null and ShoreTrip.applies(ship.action_kind):
		_process_shore(state, ship)
		return
	_trip = null
	_trip_key = Vector3i(-1, -1, -1)
	var off: Variant = BoatTrip.offset(state, ship) if ship != null else null
	visible = off != null
	if off == null:
		return
	var tiles: Vector2 = off
	position = tiles * float(ViewConstants.TILE_PX)
	if tiles.length() > 0.01:
		var back: bool = BoatTrip.is_returning(
				ship.action_kind, ship.action_progress_ticks, ship.action_total_ticks)
		rotation = BoatTrip.heading(tiles, back)


## Fetch, salvage and dig: row along the water path to the sand edge and back.
func _process_shore(state: VoyageState, ship: Ship) -> void:
	var key := Vector3i(ship.action_kind, ship.action_target_id, ship.action_landing.x * 4096 + ship.action_landing.y)
	if key != _trip_key:
		_trip_key = key
		_trip = ShoreTrip.plan(state, ship)
	visible = _trip != null
	if _trip == null:
		return
	var p: int = ship.action_progress_ticks
	var t: int = ship.action_total_ticks
	position = (_trip.boat_position(p, t) - ship.position) * float(ViewConstants.TILE_PX)
	rotation = _trip.boat_heading(p, t)


func _draw() -> void:
	# Pointing along +x: a pointed bow and two oars.
	var hull: PackedVector2Array = PackedVector2Array([
		Vector2(-14, -7), Vector2(8, -7), Vector2(16, 0), Vector2(8, 7),
		Vector2(-14, 7), Vector2(-14, -7)])
	draw_colored_polygon(hull, HULL)
	draw_polyline(hull, RIM, 2.0)
	draw_line(Vector2(-2, -7), Vector2(-6, -16), OAR, 2.0)
	draw_line(Vector2(-2, 7), Vector2(-6, 16), OAR, 2.0)
