extends Node2D
## Capture scene: two ships trade paint shots (seed 14, 2 captains). The rival
## is moved next to the player in open sea, both target each other. Check with:
##   tools/capture.sh res://presentation/capture/battle_preview.tscn 160 "" start_tick=0
## User arg start_tick=N fast-forwards silently first (default 0).

const SEED: int = 14


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.12, 0.38, 0.62))
	var sloops: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP,
		ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP]
	var voyage: Voyage = Voyage.create_from_seed(SEED, SEED, 4, 300.0, sloops)
	var state: VoyageState = voyage.get_state()
	var mine: Ship = state.ships[0]
	var rival: Ship = state.ships[1]
	# Nobody shoots within HOME_ZONE_TILES of a home dock: fight further out.
	mine.position = _open_spot(state, mine.position, 9, 11)
	rival.position = _open_spot(state, mine.position, 3, 4)
	var runner := VoyageRunner.new()
	add_child(runner)
	runner.setup(voyage)
	var view := VoyageView.new()
	add_child(view)
	view.setup(runner, VoyageArt.new())
	_target(voyage, mine, rival)
	_target(voyage, rival, mine)
	var skip: int = 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("start_tick="):
			skip = int(arg.substr(11))
	for i: int in skip:
		runner.step_once()
	runner.speed = 1.0


func _target(voyage: Voyage, shooter: Ship, victim: Ship) -> void:
	var cmd := TargetCommand.new()
	cmd.captain_id = shooter.captain_id
	cmd.ship_id = shooter.id
	cmd.tick = voyage.get_state().tick
	cmd.target_kind = TargetCommand.KIND_SHIP
	cmd.target_id = victim.id
	voyage.submit(cmd)


## An open sea position `lo` to `hi` tiles from `from` (or `from` itself).
func _open_spot(state: VoyageState, from: Vector2, lo: int, hi: int) -> Vector2:
	for r: int in range(lo, hi + 1):
		for d: Vector2i in [Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r), Vector2i(0, -r),
				Vector2i(r, r), Vector2i(-r, -r), Vector2i(r, -r), Vector2i(-r, r)]:
			var cell: Vector2i = Vector2i(from) + d
			if Passability.is_open(state.map, cell):
				return Vector2(cell) + Vector2(0.5, 0.5)
	return from
