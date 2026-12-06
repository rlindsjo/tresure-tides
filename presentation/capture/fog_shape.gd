extends Node2D
## Zoom-1 fog shape check: start area plus a sailed path revealed.

## Scene arg `single=1`: one reveal from a tile centre in open sea, framed whole.
func _ready() -> void:
	if "single=1" in OS.get_cmdline_user_args():
		_single_octagon()
		return
	var map: SeaMap = MapGenerator.generate(14, 4)
	var voyage: Voyage = Voyage.create(map, 1, 300.0,
		[ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP] as Array[int])
	var state: VoyageState = voyage.get_state()
	var player: Captain = state.captain_for_slot(0)
	var home: Vector2i = player.home_dock
	var centre := Vector2(home)
	for i: int in 3:
		FogSystem.reveal(player, map, centre + Vector2(float(i) * 1.5, float(i) * 0.5))
	FogSystem.reveal(player, map, centre + Vector2(13, 3))
	FogSystem.reveal(player, map, centre)
	var runner := VoyageRunner.new()
	add_child(runner)
	runner.setup(voyage)
	var terrain := TerrainLayer.new(); terrain.build(map); add_child(terrain)
	var fog := FogLayer.new(); add_child(fog); fog.bind(runner)
	var view := Vector2(get_viewport_rect().size)
	position = view * 0.5 - (centre + Vector2(11, 3)) * float(ViewConstants.TILE_PX)


func _single_octagon() -> void:
	var map: SeaMap = MapGenerator.generate(14, 4)
	var voyage: Voyage = Voyage.create(map, 1, 300.0,
		[ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP] as Array[int])
	var player: Captain = voyage.get_state().captain_for_slot(0)
	player.fog.fill(0)
	var centre: Vector2 = _open_sea_centre(map)
	FogSystem.reveal(player, map, centre)
	var runner := VoyageRunner.new()
	add_child(runner)
	runner.setup(voyage)
	var terrain := TerrainLayer.new(); terrain.build(map); add_child(terrain)
	var fog := FogLayer.new(); add_child(fog); fog.bind(runner)
	position = Vector2(get_viewport_rect().size) * 0.5 - centre * float(ViewConstants.TILE_PX)


## Centre of the sailable tile whose 15x15 neighbourhood is all sailable, nearest the map middle.
func _open_sea_centre(map: SeaMap) -> Vector2:
	var best: Vector2i = Vector2i(map.width / 2, map.height / 2)
	var best_d: int = 1 << 30
	for y: int in range(8, map.height - 8):
		for x: int in range(8, map.width - 8):
			var open: bool = true
			for dy: int in range(-7, 8):
				for dx: int in range(-7, 8):
					open = open and map.is_sailable(Vector2i(x + dx, y + dy))
			var d: int = (x - map.width / 2) ** 2 + (y - map.height / 2) ** 2
			if open and d < best_d:
				best_d = d
				best = Vector2i(x, y)
	return Vector2(best) + Vector2(0.5, 0.5)
