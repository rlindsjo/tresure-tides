extends Node2D
## Capture scene: terrain plus the ambience (foam, sparkle, gulls, cloud shadows) on the
## generated 4-captain map for seed 14, zoomed to fit the window. There is no voyage,
## so it feeds the layer a 20 Hz tick of its own.
## Inspect with: tools/capture.sh res://presentation/capture/ambience_preview.tscn 40

const SEED: int = 14
const CAPTAINS: int = 4

var _ambience: AmbienceLayer
var _clock := AmbienceClock.new()


func _ready() -> void:
	var map: SeaMap = MapGenerator.generate(SEED, CAPTAINS)
	var terrain := TerrainLayer.new()
	terrain.build(map)
	add_child(terrain)
	_ambience = AmbienceLayer.new()
	_ambience.build(map)
	add_child(_ambience)
	var world := Vector2(map.width, map.height) * float(ViewConstants.TILE_PX)
	var view := Vector2(get_viewport_rect().size)
	var zoom: float = minf(view.x / world.x, view.y / world.y)
	scale = Vector2(zoom, zoom)
	position = (view - world * zoom) * 0.5


func _process(delta: float) -> void:
	_clock.advance(delta)
	_ambience.set_tick(_clock.tick, _clock.alpha())
