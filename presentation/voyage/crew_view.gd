class_name CrewView
extends Node2D
## A little pirate walking from the landing beach to inland treasure and back
## while the ship digs. Child of ShipView, so its position is relative to it.

const SKIN: Color = Color(0.95, 0.78, 0.6)
const COAT: Color = Color(0.7, 0.12, 0.1)
const HAT: Color = Color(0.1, 0.1, 0.12)
const SPADE: Color = Color(0.75, 0.75, 0.8)

var _runner: VoyageRunner
var _ship_id: int = -1
var _spot_id: int = -1
var _path: Array[Vector2i] = []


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
	if ship != null and BoatTrip.uses_boat(ship.action_kind):
		_process_shore(state, ship)
		return
	if ship == null or ship.action_kind != Ship.ActionKind.DIG:
		visible = false
		_spot_id = -1
		return
	if ship.action_target_id != _spot_id:
		_spot_id = ship.action_target_id
		var spot: TreasureSpot = state.get_treasure(_spot_id)
		_path = CrewTrip.path_for(state, spot) if spot != null else ([] as Array[Vector2i])
	var off: Variant = CrewTrip.offset(ship, _path)
	visible = off != null
	if off == null:
		return
	var tiles: Vector2 = off
	position = tiles * float(ViewConstants.TILE_PX)
	var r: float = CrewTrip.reach(ship.action_kind, ship.action_progress_ticks,
			ship.action_total_ticks)
	# Dig: bob the figure.
	var bob: float = 0.12 * sin(float(ship.action_progress_ticks) * 0.8) \
			if CrewTrip.is_digging(r) else 0.0
	scale = Vector2.ONE * (1.0 + bob)


## Pirates stepping from the boat at the water's edge to the target and back.
func _process_shore(state: VoyageState, ship: Ship) -> void:
	_spot_id = -1
	scale = Vector2.ONE
	var off: Variant = CrewTrip.shore_offset(state, ship)
	visible = off != null
	if off != null:
		var tiles: Vector2 = off
		position = tiles * float(ViewConstants.TILE_PX)


func _draw() -> void:
	draw_circle(Vector2(0, -4), 6.0, COAT)
	draw_circle(Vector2(0, -12), 4.5, SKIN)
	draw_rect(Rect2(-5, -18, 10, 3), HAT)
	draw_line(Vector2(6, -6), Vector2(11, 6), SPADE, 2.0)
