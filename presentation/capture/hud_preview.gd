extends Node2D
## Capture scene: the HUD on a generated voyage (seed 14, 4 captains). The
## player sails to the nearest crate, goes home and banks, is panned away (the
## recentre button shows) and finally taps the minimap (a real mouse press and
## release into its _gui_input). Check with:
##   tools/capture.sh res://presentation/capture/hud_preview.tscn 240 captures/hud

const SEED: int = 14
const SPEED: float = 2.0
const PAN_TICK: int = 330
const MINIMAP_TICK: int = 420

var _runner: VoyageRunner
var _view: VoyageView
var _go_home_tick: int = 160
var _hud: VoyageHud


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.12, 0.38, 0.62))
	var sloops: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP,
		ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP]
	var voyage: Voyage = Voyage.create_from_seed(SEED, SEED, 4, 300.0, sloops)
	var state: VoyageState = voyage.get_state()
	_runner = VoyageRunner.new()
	add_child(_runner)
	_runner.setup(voyage)
	_runner.speed = SPEED
	_view = VoyageView.new()
	add_child(_view)
	_view.setup(_runner, VoyageArt.new())
	_hud = VoyageHud.new()
	add_child(_hud)
	_hud.setup(_runner, _view)
	_send_sail(_nearest_crate(state))
	_runner.ticked.connect(_on_ticked)


func _on_ticked(_events: Array[GameEvent]) -> void:
	var state: VoyageState = _runner.voyage.get_state()
	if state.tick == _go_home_tick:
		_send_sail(state.get_captain(_runner.player_captain_id).home_dock)
	elif state.tick == PAN_TICK:
		_view.camera.pan_by_screen(Vector2(-400.0, 120.0))
	elif state.tick == MINIMAP_TICK:
		_tap_minimap_top_left()


func _nearest_crate(state: VoyageState) -> Vector2i:
	var from: Vector2i = state.first_ship_of(_runner.player_captain_id).cell()
	var best: Vector2i = state.map.crate_points[0]
	for cell: Vector2i in state.map.crate_points:
		if Vector2(cell - from).length() < Vector2(best - from).length():
			best = cell
	return best


func _send_sail(target: Vector2i) -> void:
	var state: VoyageState = _runner.voyage.get_state()
	var cmd: Command = OrderPicker.pick(state, _runner.player_captain_id,
			state.first_ship_of(_runner.player_captain_id).id, target)
	if cmd != null:
		_runner.submit_player(cmd)
		_view.camera.recentre()


func _tap_minimap_top_left() -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(20.0, 20.0)
	_hud.minimap._gui_input(press)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	_hud.minimap._gui_input(release)
