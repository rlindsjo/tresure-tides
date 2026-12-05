class_name VoyageArt
extends RefCounted
## Texture catalogue for the voyage view. Loads each texture once and hands out
## the same instance afterwards. Slots 0..3 are red, blue, green, yellow.

const PACK: String = "res://assets/kenney_pirate-pack/"
## Kenney ship numbers (ship (N).png) per slot: red, blue, green, yellow sails.
const SHIP_NUMBERS: Array[int] = [3, 5, 4, 6]
## Kenney flag numbers (flag (N).png) per slot, same colour order.
const FLAG_NUMBERS: Array[int] = [3, 5, 4, 6]
## Grey/black hull used for wrecks.
const WRECK_SHIP_NUMBER: int = 19
const CRATE_PART: String = "wood (3)"
const CANNONBALL_PART: String = "cannonBall"
const SLOT_COUNT: int = 4

var _cache: Dictionary = {}


func ship_texture(slot: int) -> Texture2D:
	return _load(PACK + "Ships/ship (%d).png" % SHIP_NUMBERS[_slot(slot)])


func wreck_texture() -> Texture2D:
	return _load(PACK + "Ships/ship (%d).png" % WRECK_SHIP_NUMBER)


## Wood and fish crates share one picture (the pack has a single crate).
func crate_texture(_kind: String) -> Texture2D:
	return _load(PACK + "Ship parts/%s.png" % CRATE_PART)


func flag_texture(slot: int) -> Texture2D:
	return _load(PACK + "Ship parts/flag (%d).png" % FLAG_NUMBERS[_slot(slot)])


## A red X marking buried treasure, drawn in code (the pack has none).
func treasure_texture() -> Texture2D:
	if not _cache.has("treasure"):
		_cache["treasure"] = _make_x_texture()
	return _cache["treasure"]


func cannonball_texture() -> Texture2D:
	return _load(PACK + "Ship parts/%s.png" % CANNONBALL_PART)


func _slot(slot: int) -> int:
	return posmod(slot, SLOT_COUNT)


func _load(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


func _make_x_texture() -> Texture2D:
	var size: int = 32
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var ink: Color = Color("b3261e")
	var edge: Color = Color("5a1410")
	for i in range(4, size - 4):
		for t in range(-3, 4):
			var w: int = 3 - absi(t)
			var c: Color = edge if absi(t) == 3 else ink
			if w >= 0:
				_put(img, i + t, i, c)
				_put(img, size - 1 - i + t, i, c)
	return ImageTexture.create_from_image(img)


func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)
