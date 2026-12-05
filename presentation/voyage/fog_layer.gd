class_name FogLayer
extends Node2D
## Soft dark fog over the unexplored map, from the player's captain.fog.
## One pixel per tile, scaled up with linear filtering for soft edges; it
## extends MARGIN tiles past the map edge.

const MARGIN: int = 6

var fog_image: FogImage
var _runner: VoyageRunner
var _sprite: Sprite2D


func bind(runner: VoyageRunner) -> void:
	_runner = runner
	var map: SeaMap = runner.voyage.get_state().map
	fog_image = FogImage.new(map.width, map.height, MARGIN)
	z_index = ViewConstants.Z_FOG
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.scale = Vector2.ONE * float(ViewConstants.TILE_PX)
	_sprite.position = Vector2.ONE * float(-MARGIN * ViewConstants.TILE_PX)
	add_child(_sprite)
	runner.ticked.connect(_on_ticked)
	refresh()


func refresh() -> void:
	var player: Captain = _runner.voyage.get_state().get_captain(_runner.player_captain_id)
	if player == null:
		return
	if fog_image.refresh(player.fog):
		_sprite.texture = fog_image.texture


func _on_ticked(_events: Array[GameEvent]) -> void:
	refresh()
