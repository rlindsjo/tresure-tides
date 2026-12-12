extends Node2D
## Capture scene: a ship stopped at the stop cell of the loot site with the
## longest boat row (M2d), doing the trip. User args: kind=dig (default),
## fetch or salvage; seed=N picks the map. Check with:
##   tools/capture.sh res://presentation/capture/shore_trip_preview.tscn 300 "" kind=dig

var _runner: VoyageRunner


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.12, 0.38, 0.62))
	var kind: String = "dig"
	var seed_value: int = 14
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("kind="):
			kind = arg.substr(5)
		elif arg.begins_with("seed="):
			seed_value = int(arg.substr(5))
	var sloops: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP,
		ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP]
	var voyage: Voyage = Voyage.create_from_seed(seed_value, seed_value, 4, 300.0, sloops)
	var state: VoyageState = voyage.get_state()
	var player: Captain = state.captain_for_slot(0)
	for i: int in player.fog.size():
		player.fog[i] = 1
	var stop: Vector2i = Vector2i.ZERO
	var site: Vector2i = Vector2i.ZERO
	var best: int = -1
	match kind:
		"fetch":
			for c: Crate in state.crates:
				if c.kind == "wood" and c.boat_tiles * 4 + c.walk_tiles > best:
					best = c.boat_tiles * 4 + c.walk_tiles
					stop = c.landing
					site = c.tile
		"salvage":
			for w: Wreck in state.wrecks:
				if w.boat_tiles > best:
					best = w.boat_tiles
					stop = w.landing
					site = w.tile
		_:
			for t: TreasureSpot in state.treasure:
				if t.boat_tiles * 4 + t.walk_tiles > best:
					best = t.boat_tiles * 4 + t.walk_tiles
					stop = t.access
					site = t.tile
			for t2: TreasureSpot in state.treasure:
				player.known_treasure.append(t2.id)
	print("kind=", kind, " stop=", stop, " site=", site)
	state.ships[0].position = Vector2(stop) + Vector2(0.5, 0.5)
	_runner = VoyageRunner.new()
	add_child(_runner)
	_runner.setup(voyage)
	var terrain := TerrainLayer.new()
	terrain.build(state.map)
	add_child(terrain)
	var view := VoyageView.new()
	add_child(view)
	view.setup(_runner, VoyageArt.new())
	var cam := Camera2D.new()
	cam.position = (Vector2(stop) + Vector2(site)) * 0.5 * float(ViewConstants.TILE_PX) \
			+ Vector2(32, 32)
	cam.zoom = Vector2(2.0, 2.0)
	add_child(cam)
