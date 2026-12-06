class_name FogImage
extends RefCounted
## The fog as a small RGBA image: `tint` coloured (black by default), alpha 0 where revealed, FOG_ALPHA where not.
## One pixel per tile, plus `margin` tiles of fog all round (the sea beyond the
## map is dark too). The minimap can reuse this with margin 0.
## `refresh()` re-uploads to the texture only when the fog bytes changed.

const FOG_ALPHA: float = 1.0

var margin: int = 0
## RGB of the fogged pixels (constructor argument; the world fog is coloured in the shader).
var tint: Color = Color.BLACK
var image: Image
var texture: ImageTexture
## How many times the image was rebuilt and uploaded (tests count these).
var upload_count: int = 0

var _width: int = 0
var _height: int = 0
var _last_fog: PackedByteArray = PackedByteArray()


func _init(map_width: int = 1, map_height: int = 1, new_margin: int = 0,
		new_tint: Color = Color.BLACK) -> void:
	tint = new_tint
	_width = map_width
	_height = map_height
	margin = new_margin


## Image width and height in pixels (map plus margins).
func pixel_size() -> Vector2i:
	return Vector2i(_width + 2 * margin, _height + 2 * margin)


## Re-uploads if `fog` differs from the last one seen. True if it did.
func refresh(fog: PackedByteArray) -> bool:
	if upload_count > 0 and fog == _last_fog:
		return false
	_last_fog = fog.duplicate()
	var size: Vector2i = pixel_size()
	image = Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8,
			bytes_for(fog, _width, _height, margin, tint))
	if texture == null:
		texture = ImageTexture.create_from_image(image)
	else:
		texture.update(image)
	upload_count += 1
	return true


## RGBA8 bytes for a fog array (1 = revealed) of width x height tiles with
## `margin` fully fogged tiles all round.
static func bytes_for(fog: PackedByteArray, width: int, height: int, margin: int = 0,
		color: Color = Color.BLACK) -> PackedByteArray:
	var w: int = width + 2 * margin
	var h: int = height + 2 * margin
	var fogged: int = roundi(FOG_ALPHA * 255.0)
	var out := PackedByteArray()
	out.resize(w * h * 4)  # zero filled: black, alpha 0
	for y: int in h:
		for x: int in w:
			var fx: int = x - margin
			var fy: int = y - margin
			var seen: bool = fx >= 0 and fy >= 0 and fx < width and fy < height \
					and fog[fy * width + fx] == 1
			if not seen:
				var i: int = (y * w + x) * 4
				out[i] = color.r8
				out[i + 1] = color.g8
				out[i + 2] = color.b8
				out[i + 3] = fogged
	return out
