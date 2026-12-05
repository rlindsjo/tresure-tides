extends Node2D
## Capture scene: terrain, loot and fog on the seed-14 map with the player's fog
## partly revealed, some claims, and a known treasure under fog.
## Inspect with: tools/capture.sh res://presentation/capture/loot_preview.tscn 2

const SEED: int = 14


func _ready() -> void:
	var map: SeaMap = MapGenerator.generate(SEED, 4)
	var voyage: Voyage = Voyage.create(map, 1, 300.0,
		[ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP] as Array[int])
	var state: VoyageState = voyage.get_state()
	var player: Captain = state.captain_for_slot(0)
	_reveal_half(state, player)
	_stage_claims(state)
	if not state.treasure.is_empty():
		player.known_treasure.append(state.treasure[state.treasure.size() - 1].id)
	var runner := VoyageRunner.new()
	add_child(runner)
	runner.setup(voyage)
	var terrain := TerrainLayer.new()
	terrain.build(map)
	add_child(terrain)
	var loot := LootLayer.new()
	add_child(loot)
	loot.bind(runner, VoyageArt.new())
	var fog := FogLayer.new()
	add_child(fog)
	fog.bind(runner)
	var world := Vector2(map.width, map.height) * float(ViewConstants.TILE_PX)
	var view := Vector2(get_viewport_rect().size)
	var zoom: float = minf(view.x / world.x, view.y / world.y)
	scale = Vector2(zoom, zoom)
	position = (view - world * zoom) * 0.5


## Left 60 percent of the map plus a disc around each dock.
func _reveal_half(state: VoyageState, player: Captain) -> void:
	var m: SeaMap = state.map
	for y in m.height:
		for x in m.width:
			if x < m.width * 6 / 10:
				player.fog[y * m.width + x] = 1


## Alternate owners across the harbour islands (the last one stays unclaimed).
func _stage_claims(state: VoyageState) -> void:
	for i in state.claims.size() - 1:
		state.claims[i].owner = state.captains[i % state.captains.size()].id
