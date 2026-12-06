class_name FogLayer
extends Node2D
## Soft fog (colour from FogStyle) over the unexplored map, from the player's captain.fog.
## One pixel per tile, scaled up with linear filtering; fog.gdshader blurs and
## thresholds the mask so the edge is round and narrow. It extends MARGIN tiles
## past the map edge.

## Shader tuning: blur radius in tiles, and the blurred-alpha range of the soft edge.
const BLUR_RADIUS: float = 0.9
const EDGE_LOW: float = 0.40
const EDGE_HIGH: float = 0.60
const SHADER: Shader = preload("res://presentation/voyage/fog.gdshader")

const MARGIN: int = 6

var fog_image: FogImage
var _runner: VoyageRunner
var _sprite: Sprite2D


## The fog sprite (tests inspect its material).
func sprite() -> Sprite2D:
	return _sprite


func bind(runner: VoyageRunner) -> void:
	_runner = runner
	var map: SeaMap = runner.voyage.get_state().map
	fog_image = FogImage.new(map.width, map.height, MARGIN)
	z_index = ViewConstants.Z_FOG
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("blur_radius", BLUR_RADIUS)
	mat.set_shader_parameter("edge_low", EDGE_LOW)
	mat.set_shader_parameter("edge_high", EDGE_HIGH)
	mat.set_shader_parameter("fog_color", FogStyle.color_of(FogStyle.current))
	mat.set_shader_parameter("noise_amount", FogStyle.noise_of(FogStyle.current))
	_sprite.material = mat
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
