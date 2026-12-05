extends Node2D
## Capture scene: seed 14, 4 captains, the player gets a SailTo order and sails
## while the camera follows. Check with:
##   tools/capture.sh res://presentation/capture/ships_preview.tscn 60

const SEED: int = 14
var _runner: VoyageRunner


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.12, 0.38, 0.62))
	var sloops: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP,
		ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP]
	var voyage: Voyage = Voyage.create_from_seed(SEED, SEED, 4, 300.0, sloops)
	_runner = VoyageRunner.new()
	add_child(_runner)
	_runner.setup(voyage)
	var view := VoyageView.new()
	add_child(view)
	view.setup(_runner, VoyageArt.new())
	var terrain := TerrainLayer.new()
	terrain.build(voyage.get_state().map)
	view.add_child(terrain)
	view.move_child(terrain, 0)
	var ship: Ship = voyage.get_state().get_ship(_runner.player_captain_id)
	_order_somewhere(voyage.get_state())


## Tries cells about 10 to 16 tiles away until the sim accepts a SailTo.
func _order_somewhere(state: VoyageState) -> void:
	var from: Vector2i = state.get_ship(_runner.player_captain_id).cell()
	for r: int in range(12, 4, -1):
		for d: Vector2i in [Vector2i(r, 0), Vector2i(0, r), Vector2i(r, r), Vector2i(r, -r), Vector2i(-r, r)]:
			var cmd: Command = OrderPicker.pick(state, _runner.player_captain_id, from + d)
			if cmd != null and _runner.submit_player(cmd):
				return
