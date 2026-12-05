extends Node2D
## Capture scene: the HUD on a generated voyage (seed 14, 4 captains). The
## player sails to the nearest crate, goes home and banks, is panned away (the
## recentre button shows) and finally flips to the overview. Check with:
##   tools/capture.sh res://presentation/capture/hud_preview.tscn 240 captures/hud

const SEED: int = 14
const SPEED: float = 2.0
const PAN_TICK: int = 330
const OVERVIEW_TICK: int = 420

var _runner: VoyageRunner
var _view: VoyageView
var _go_home_tick: int = 160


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
	var terrain := TerrainLayer.new()
	terrain.build(state.map)
	_view.add_child(terrain)
	_view.move_child(terrain, 0)
	var hud := VoyageHud.new()
	add_child(hud)
	hud.setup(_runner, _view)
	# Preview only: let the player know a treasure spot so the X shows through fog.
	var player: Captain = state.get_captain(_runner.player_captain_id)
	if not state.treasure.is_empty():
		player.known_treasure.append(state.treasure[0].id)
	_send_sail(_nearest_crate(state))
	_runner.ticked.connect(_on_ticked)


func _on_ticked(_events: Array[GameEvent]) -> void:
	var state: VoyageState = _runner.voyage.get_state()
	if state.tick == _go_home_tick:
		_send_sail(state.get_captain(_runner.player_captain_id).home_dock)
	elif state.tick == PAN_TICK:
		_view.camera.pan_by_screen(Vector2(-400.0, 120.0))
	elif state.tick == OVERVIEW_TICK:
		_view.camera.toggle_overview()


func _nearest_crate(state: VoyageState) -> Vector2i:
	var from: Vector2i = state.get_ship(_runner.player_captain_id).cell()
	var best: Vector2i = state.map.crate_points[0]
	for cell: Vector2i in state.map.crate_points:
		if Vector2(cell - from).length() < Vector2(best - from).length():
			best = cell
	return best


func _send_sail(target: Vector2i) -> void:
	var state: VoyageState = _runner.voyage.get_state()
	var cmd: Command = OrderPicker.pick(state, _runner.player_captain_id, target)
	if cmd != null:
		_runner.submit_player(cmd)
		_view.camera.recentre()
