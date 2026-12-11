extends Node2D
## Capture scene: terrain plus the ambience (shimmer, gulls, cloud shadows) on the
## generated 4-captain map for seed 14, zoomed to fit the window.
## Inspect with: tools/capture.sh res://presentation/capture/ambience_preview.tscn 40

const SEED: int = 14
const CAPTAINS: int = 4


func _ready() -> void:
	var map: SeaMap = MapGenerator.generate(SEED, CAPTAINS)
	var terrain := TerrainLayer.new()
	terrain.build(map)
	add_child(terrain)
	var ambience := AmbienceLayer.new()
	ambience.build(map)
	add_child(ambience)
	var world := Vector2(map.width, map.height) * float(ViewConstants.TILE_PX)
	var view := Vector2(get_viewport_rect().size)
	var zoom: float = minf(view.x / world.x, view.y / world.y)
	scale = Vector2(zoom, zoom)
	position = (view - world * zoom) * 0.5
