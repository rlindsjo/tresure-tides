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
const CANNONBALL_PART: String = "cannonBall"
const SLOT_COUNT: int = 4

var _cache: Dictionary = {}


func ship_texture(slot: int) -> Texture2D:
	return _load(PACK + "Ships/ship (%d).png" % SHIP_NUMBERS[_slot(slot)])


func wreck_texture() -> Texture2D:
	return _load(PACK + "Ships/ship (%d).png" % WRECK_SHIP_NUMBER)


## A 32 px crate drawn in code (the pack has none; its wood parts are planks):
## light brown with a cross for "wood", dark brown with a white fish for "fish".
## Any other kind is drawn as wood.
func crate_texture(kind: String) -> Texture2D:
	var key: String = "crate_fish" if kind == "fish" else "crate_wood"
	if not _cache.has(key):
		_cache[key] = _make_crate_texture(kind == "fish")
	return _cache[key]


## The pack's flags are tiny 6x22 pennants; callers scale them up (T4 claim flags).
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
			var c: Color = edge if absi(t) == 3 else ink
			_put(img, i + t, i, c)
			_put(img, size - 1 - i + t, i, c)
	return ImageTexture.create_from_image(img)


func _make_crate_texture(fish: bool) -> Texture2D:
	var size: int = 32
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var body: Color = Color("8a5a2b") if fish else Color("b27a3e")
	var edge: Color = Color("3a220c") if fish else Color("5e3a17")
	img.fill_rect(Rect2i(2, 2, size - 4, size - 4), edge)
	img.fill_rect(Rect2i(4, 4, size - 8, size - 8), body)
	if fish:
		_draw_fish(img)
	else:
		for i in range(4, size - 4):
			_put(img, i, i, edge)
			_put(img, size - 1 - i, i, edge)
	return ImageTexture.create_from_image(img)


## White fish pointing left: an ellipse body, a triangle tail and a dark eye.
func _draw_fish(img: Image) -> void:
	for y in range(10, 23):
		for x in range(7, 22):
			var dx: float = (float(x) - 14.0) / 7.5
			var dy: float = (float(y) - 16.0) / 5.5
			if dx * dx + dy * dy <= 1.0:
				_put(img, x, y, Color.WHITE)
	for x in range(21, 27):
		var half: int = x - 20
		for y in range(16 - half, 17 + half):
			_put(img, x, y, Color.WHITE)
	_put(img, 10, 14, Color("3a220c"))
	_put(img, 11, 14, Color("3a220c"))


func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)
