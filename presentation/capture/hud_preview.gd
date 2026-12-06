extends Node2D
## Capture scene: the HUD on a generated voyage (seed 14, 4 captains). The
## player sails to the nearest crate, goes home and banks, is panned away (the
## recentre button shows) and finally taps the minimap (a real mouse press and
## release into its _gui_input). It starts with the player's ship moored at an
## owned harbour island with 10 gold (buy button shown), buys a sloop at tick
## BUY_TICK, selects the new ship through the strip and sends it to a crate,
## so the strip shows two entries. Check with:
##   tools/capture.sh res://presentation/capture/hud_preview.tscn 240 captures/hud

const SEED: int = 14
const SPEED: float = 2.0
const PAN_TICK: int = 330
const MINIMAP_TICK: int = 420
const BUY_TICK: int = 30
const SELECT_NEW_TICK: int = 50
const FIRST_ORDER_TICK: int = 70

var _runner: VoyageRunner
var _view: VoyageView
var _go_home_tick: int = 160
var _hud: VoyageHud
var _new_ship_crate: Vector2i = Vector2i(-1, -1)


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
	_moor_at_own_harbour(state)
	_runner.ticked.connect(_on_ticked)


func _on_ticked(_events: Array[GameEvent]) -> void:
	var state: VoyageState = _runner.voyage.get_state()
	if state.tick == BUY_TICK:
		_hud.buy_button.pressed.emit()
	elif state.tick == SELECT_NEW_TICK:
		var strip: VBoxContainer = _hud.strip_box
		if strip.get_child_count() > 1:
			(strip.get_child(1) as Button).pressed.emit()
			_new_ship_crate = _nearest_crate(state, _runner.selected_ship().cell(), Vector2i(-1, -1))
			_send_sail(_new_ship_crate)
	elif state.tick == FIRST_ORDER_TICK:
		var first: Ship = state.first_ship_of(_runner.player_captain_id)
		_send_sail(_nearest_crate(state, first.cell(), _new_ship_crate), first.id)
	elif state.tick == _go_home_tick:
		_send_sail(state.get_captain(_runner.player_captain_id).home_dock)
	elif state.tick == PAN_TICK:
		_view.camera.pan_by_screen(Vector2(-400.0, 120.0))
	elif state.tick == MINIMAP_TICK:
		_tap_minimap_top_left()


## Claims the nearest harbour island for the player and moors its ship on the
## dock with the gold for a sloop.
func _moor_at_own_harbour(state: VoyageState) -> void:
	var ship: Ship = state.first_ship_of(_runner.player_captain_id)
	var best: IslandSite = null
	for island: IslandSite in state.map.islands:
		if island.harbour and (best == null or Vector2(island.dock - ship.cell()).length() \
				< Vector2(best.dock - ship.cell()).length()):
			best = island
	state.get_claim(best.id).owner = _runner.player_captain_id
	ship.position = Vector2(best.dock) + Vector2(0.5, 0.5)
	ship.purse = FleetRules.SHIP_PRICE
	_runner.step_once()  # refresh smoothing, the fog and the HUD at the new place
	_view.camera.recentre()


## The crate point nearest to `from`, leaving out `skip`.
func _nearest_crate(state: VoyageState, from: Vector2i, skip: Vector2i) -> Vector2i:
	var best: Vector2i = state.map.crate_points[0]
	for cell: Vector2i in state.map.crate_points:
		if cell != skip and (best == skip or Vector2(cell - from).length() < Vector2(best - from).length()):
			best = cell
	return best


## Orders `ship_id` (default: the selected ship) to sail to `target`.
func _send_sail(target: Vector2i, ship_id: int = -1) -> void:
	var state: VoyageState = _runner.voyage.get_state()
	var cmd: Command = OrderPicker.pick(state, _runner.player_captain_id,
			ship_id if ship_id >= 0 else _runner.selection.selected_id, target)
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
