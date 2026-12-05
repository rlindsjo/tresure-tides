extends Node2D
## Capture scene: the generated 4-captain map for seed 14 (TERRAIN_SEED and
## TERRAIN_CAPTAINS override), zoomed to fit the window.
## Inspect with: tools/capture.sh res://presentation/capture/terrain_preview.tscn 2

const SEED: int = 14
const CAPTAINS: int = 4


func _ready() -> void:
	var map: SeaMap = MapGenerator.generate(_env_int("TERRAIN_SEED", SEED), _env_int("TERRAIN_CAPTAINS", CAPTAINS))
	var layer := TerrainLayer.new()
	layer.build(map)
	add_child(layer)
	var world := Vector2(map.width, map.height) * float(ViewConstants.TILE_PX)
	var view := Vector2(get_viewport_rect().size)
	var zoom: float = minf(view.x / world.x, view.y / world.y)
	scale = Vector2(zoom, zoom)
	position = (view - world * zoom) * 0.5
	_apply_focus(view)


## Optional close-up: TERRAIN_FOCUS="tile_x,tile_y,zoom" centres that tile.
func _apply_focus(view: Vector2) -> void:
	var parts: PackedStringArray = OS.get_environment("TERRAIN_FOCUS").split(",")
	if parts.size() != 3:
		return
	var zoom: float = parts[2].to_float()
	var center := Vector2(parts[0].to_float(), parts[1].to_float()) * float(ViewConstants.TILE_PX)
	scale = Vector2(zoom, zoom)
	position = view * 0.5 - center * zoom


func _env_int(name: String, fallback: int) -> int:
	var v: String = OS.get_environment(name)
	return v.to_int() if v != "" else fallback
