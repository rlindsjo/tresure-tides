extends Node2D
## Capture scene: a ship given a close work order to a loot site, doing the trip.
## User args: kind=dig (default), fetch or salvage; seed=N picks the map;
## dist=N starts the ship N..N+2 tiles away (default 4, zoomed out above 6);
## sail=1 gives a plain sail order to the site instead of a work order. Check with:
##   tools/capture.sh res://presentation/capture/shore_trip_preview.tscn 300 "" kind=dig

var _runner: VoyageRunner


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.12, 0.38, 0.62))
	var kind: String = "dig"
	var seed_value: int = 14
	var dist: int = 4
	var sail: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("kind="):
			kind = arg.substr(5)
		elif arg.begins_with("dist="):
			dist = int(arg.substr(5))
		elif arg == "sail=1":
			sail = true
		elif arg.begins_with("seed="):
			seed_value = int(arg.substr(5))
	var sloops: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP,
		ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP]
	var voyage: Voyage = Voyage.create_from_seed(seed_value, seed_value, 4, 300.0, sloops)
	var state: VoyageState = voyage.get_state()
	var player: Captain = state.captain_for_slot(0)
	for i: int in player.fog.size():
		player.fog[i] = 1
	var kind_name: String = WorkSiteCommand.KIND_TREASURE
	var site: Vector2i = Vector2i.ZERO
	var site_id: int = -1
	match kind:
		"fetch":
			kind_name = WorkSiteCommand.KIND_CRATE
			for c: Crate in state.crates:
				if c.is_beach() and c.is_present():
					site = c.tile
					site_id = c.id
					break
		"salvage":
			kind_name = WorkSiteCommand.KIND_WRECK
			if not state.wrecks.is_empty():
				site = state.wrecks[0].tile
				site_id = state.wrecks[0].id
		_:
			for t: TreasureSpot in state.treasure:
				player.known_treasure.append(t.id)
			if not state.treasure.is_empty():
				site = state.treasure[0].tile
				site_id = state.treasure[0].id
	# Start the ship 4 to 6 tiles from the site, on open sea: a close order.
	var start: Vector2i = Vector2i(-1, -1)
	for r: int in range(dist, dist + 3):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var c2: Vector2i = site + Vector2i(dx, dy)
				if start.x < 0 and maxi(absi(dx), absi(dy)) == r and state.map.is_sailable(c2):
					start = c2
	print("kind=", kind, " site=", site, " start=", start)
	var ship: Ship = state.ships[0]
	ship.position = Vector2(start) + Vector2(0.5, 0.5)
	if sail:
		var go := SailToCommand.new()
		go.captain_id = player.id
		go.ship_id = ship.id
		go.tick = state.tick
		go.target = site
		print("sail ordered: ", voyage.submit(go))
	else:
		var cmd := WorkSiteCommand.new()
		cmd.captain_id = player.id
		cmd.ship_id = ship.id
		cmd.tick = state.tick
		cmd.site_kind = kind_name
		cmd.site_id = site_id
		print("ordered: ", voyage.submit(cmd))
	var stop: Vector2i = start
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
	cam.zoom = Vector2(2.0, 2.0) if dist <= 6 else Vector2(1.0, 1.0)
	add_child(cam)
