extends Node2D
## Capture scene: one harbour island at zoom 3 with the flair props, unclaimed
## or claimed (flag in the owner's colour). User args: claimed=0 (default) or 1.
## Inspect with: tools/capture.sh res://presentation/capture/harbour_props_preview.tscn 2 "" claimed=1

const SEED: int = 14
const ZOOM: float = 3.0


func _ready() -> void:
	var claimed: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "claimed=1":
			claimed = true
	var map: SeaMap = MapGenerator.generate(SEED, 4)
	var voyage: Voyage = Voyage.create(map, 1, 300.0,
		[ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP] as Array[int])
	var state: VoyageState = voyage.get_state()
	var player: Captain = state.captain_for_slot(0)
	var island: IslandSite = map.get_island(state.claims[0].island_id)
	for y in map.height:
		for x in map.width:
			player.fog[y * map.width + x] = 1
	if claimed:
		state.claims[0].owner = player.id
	var runner := VoyageRunner.new()
	add_child(runner)
	runner.setup(voyage)
	var terrain := TerrainLayer.new()
	terrain.build(map)
	add_child(terrain)
	var props := HarbourPropLayer.new()
	add_child(props)
	props.bind(state)
	var loot := LootLayer.new()
	add_child(loot)
	loot.bind(runner, VoyageArt.new())
	var centre: Vector2 = Vector2(island.dock) + Vector2(2.0, 0.0)
	var view := Vector2(get_viewport_rect().size)
	scale = Vector2(ZOOM, ZOOM)
	position = view * 0.5 - (centre + Vector2(0.5, 0.5)) * float(ViewConstants.TILE_PX) * ZOOM
	print("island=", island.id, " dock=", island.dock, " claimed=", claimed)
