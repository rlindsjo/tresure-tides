class_name CrewView
extends Node2D
## A little pirate riding the boat, then walking the land path to the crate,
## wreck or treasure and back while the ship works. Island claims use the
## straight CrewTrip walk. Child of ShipView, so its position is relative to it.

const SKIN: Color = Color(0.95, 0.78, 0.6)
const COAT: Color = Color(0.7, 0.12, 0.1)
const HAT: Color = Color(0.1, 0.1, 0.12)
const SPADE: Color = Color(0.75, 0.75, 0.8)

var _runner: VoyageRunner
var _ship_id: int = -1
var _trip: ShoreTrip = null
var _trip_key: Vector3i = Vector3i(-1, -1, -1)


func setup(runner: VoyageRunner, ship_id: int) -> void:
	_runner = runner
	_ship_id = ship_id
	# Above the known-treasure X (Z_KNOWN_TREASURE), or the X hides the digger.
	# Relative to ShipView, which sits at Z_SHIPS + 1.
	z_index = ViewConstants.Z_KNOWN_TREASURE - ViewConstants.Z_SHIPS
	visible = false


func _process(_delta: float) -> void:
	var state: VoyageState = _runner.voyage.get_state()
	var ship: Ship = state.get_ship(_ship_id)
	scale = Vector2.ONE
	if ship != null and ShoreTrip.applies(ship.action_kind):
		_process_trip(state, ship)
		return
	_trip = null
	_trip_key = Vector3i(-1, -1, -1)
	var off: Variant = CrewTrip.shore_offset(state, ship) if ship != null else null
	visible = off != null
	if off != null:
		var tiles: Vector2 = off
		position = tiles * float(ViewConstants.TILE_PX)


## Fetch, salvage and dig: ride in the boat, walk the land path, work, return.
func _process_trip(state: VoyageState, ship: Ship) -> void:
	var key := Vector3i(ship.action_kind, ship.action_target_id,
			ship.action_landing.x * 4096 + ship.action_landing.y)
	if key != _trip_key:
		_trip_key = key
		_trip = ShoreTrip.plan(state, ship)
	visible = _trip != null
	if _trip == null:
		return
	var p: int = ship.action_progress_ticks
	var t: int = ship.action_total_ticks
	var at: Vector2 = _trip.crew_position(p, t)
	position = (at - ship.position) * float(ViewConstants.TILE_PX)
	if _trip.is_dig and _trip.crew_working(p, t):
		scale = Vector2.ONE * (1.0 + 0.12 * sin(float(p) * 0.8))


func _draw() -> void:
	draw_circle(Vector2(0, -4), 6.0, COAT)
	draw_circle(Vector2(0, -12), 4.5, SKIN)
	draw_rect(Rect2(-5, -18, 10, 3), HAT)
	draw_line(Vector2(6, -6), Vector2(11, 6), SPADE, 2.0)
