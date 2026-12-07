extends Node2D
## Capture scene: a scripted M3 voyage (seed 14, 4 sloops). Ship 0 is moved next to
## the first merchant in open sea and raids it (merchant hits, dropped cargo, port
## safety drop); a rival ship is then moved in and the two trade paint until one is
## drenched. The camera follows ship 0. Check with:
##   tools/capture.sh res://presentation/capture/m3_voyage_preview.tscn 400 captures/m3_voyage
## User arg start_tick=N fast-forwards silently after the staging (default 0).

const SEED: int = 14
const RIVAL_AFTER_TICKS: int = 120

var _voyage: Voyage
var _runner: VoyageRunner
var _rival_sent: bool = false
var _stage_tick: int = 0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.12, 0.38, 0.62))
	var sloops: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP,
		ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP]
	_voyage = Voyage.create_from_seed(SEED, SEED, 4, 300.0, sloops)
	var state: VoyageState = _voyage.get_state()
	# Run silently until a merchant is on the map, then stage the raid next to it.
	var guard: int = 0
	while guard < 3000 and (state.merchants.is_empty() \
			or CannonSystem.in_home_zone(state, state.merchants[0].position) \
			or _open_spot(state, state.merchants[0].position, 2, 3) == state.merchants[0].position):
		_voyage.step()
		guard += 1
	_runner = VoyageRunner.new()
	add_child(_runner)
	_runner.setup(_voyage)
	var view := VoyageView.new()
	add_child(view)
	view.setup(_runner, VoyageArt.new())
	if state.merchants.is_empty():
		push_error("m3_voyage_preview: no merchant spawned")
		return
	var merchant: Merchant = state.merchants[0]
	var mine: Ship = state.ships[0]
	mine.position = _open_spot(state, merchant.position, 3, 5)
	_stage_tick = state.tick
	_command(mine, TargetCommand.KIND_MERCHANT, merchant.id)
	# Two more raiders (ships 2 and 3) so the merchant takes its three hits before it leaves.
	for i: int in [2, 3]:
		var helper: Ship = state.ships[i]
		helper.position = _open_spot(state, merchant.position, 2 + i, 5)
		_command(helper, TargetCommand.KIND_MERCHANT, merchant.id)
	var skip: int = 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("start_tick="):
			skip = int(arg.substr(11))
	for i: int in skip:
		_step()
	_runner.speed = 1.0


func _process(_delta: float) -> void:
	if _voyage == null:
		return
	var state: VoyageState = _voyage.get_state()
	if not _rival_sent and state.tick >= _stage_tick + RIVAL_AFTER_TICKS:
		_rival_sent = true
		var mine: Ship = state.ships[0]
		var rival: Ship = state.ships[1]
		rival.position = _open_spot(state, mine.position, 3, 4)
		_command(mine, TargetCommand.KIND_SHIP, rival.id)
		_command(rival, TargetCommand.KIND_SHIP, mine.id)


func _step() -> void:
	_runner.step_once()
	_process(0.0)


func _command(shooter: Ship, kind: String, target_id: int) -> void:
	var cmd := TargetCommand.new()
	cmd.captain_id = shooter.captain_id
	cmd.ship_id = shooter.id
	cmd.tick = _voyage.get_state().tick
	cmd.target_kind = kind
	cmd.target_id = target_id
	_voyage.submit(cmd)


## An open sea position `lo` to `hi` tiles from `from` (or `from` itself).
func _open_spot(state: VoyageState, from: Vector2, lo: int, hi: int) -> Vector2:
	for r: int in range(lo, hi + 1):
		for d: Vector2i in [Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r), Vector2i(0, -r),
				Vector2i(r, r), Vector2i(-r, -r), Vector2i(r, -r), Vector2i(-r, r)]:
			var cell: Vector2i = Vector2i(from) + d
			if Passability.is_open(state.map, cell) \
					and not CannonSystem.in_home_zone(state, Vector2(cell) + Vector2(0.5, 0.5)):
				return Vector2(cell) + Vector2(0.5, 0.5)
	return from
