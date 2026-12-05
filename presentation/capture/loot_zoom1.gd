extends Node2D
## Zoom-1 view between the player home dock and the nearest harbour island (loot and fog check).

func _ready() -> void:
	var map: SeaMap = MapGenerator.generate(14, 4)
	var voyage: Voyage = Voyage.create(map, 1, 300.0,
		[ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP] as Array[int])
	var state: VoyageState = voyage.get_state()
	var player: Captain = state.captain_for_slot(0)
	var home: Vector2i = player.home_dock
	# nearest harbour island dock
	var best: IslandSite = null
	for cl: IslandClaim in state.claims:
		var isl: IslandSite = map.get_island(cl.island_id)
		if best == null or Vector2(isl.dock).distance_to(Vector2(home)) < Vector2(best.dock).distance_to(Vector2(home)):
			best = isl
	var centre: Vector2 = Vector2(maxi(home.x, 10), maxi(home.y, 6))
	if OS.get_environment("PROBE_CX") != "": centre = Vector2(float(OS.get_environment("PROBE_CX")), float(OS.get_environment("PROBE_CY")))
	# reveal a band: everything left of centre.x + 4 within view
	for y in map.height:
		for x in map.width:
			if x <= int(centre.x) + 4:
				player.fog[y * map.width + x] = 1
	if state.claims.size() > 1:
		for cl2: IslandClaim in state.claims:
			if cl2.island_id == best.id: cl2.owner = state.captains[1].id
	if not state.treasure.is_empty():
		player.known_treasure.append(state.treasure[state.treasure.size() - 1].id)
	print("home=", home, " island=", best.dock, " centre=", centre)
	for c: Crate in state.crates: print("crate ", c.tile)
	for w: Wreck in state.wrecks: print("wreck ", w.tile)
	var runner := VoyageRunner.new()
	add_child(runner)
	runner.setup(voyage)
	var terrain := TerrainLayer.new(); terrain.build(map); add_child(terrain)
	var loot := LootLayer.new(); add_child(loot); loot.bind(runner, VoyageArt.new())
	var fog := FogLayer.new(); add_child(fog); fog.bind(runner)
	var view := Vector2(get_viewport_rect().size)
	position = view * 0.5 - (centre + Vector2(0.5, 0.5)) * float(ViewConstants.TILE_PX)
