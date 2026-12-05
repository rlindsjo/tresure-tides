extends Node2D
## Zoom-1 fog shape check: start area plus a sailed path revealed.

func _ready() -> void:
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
