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
	if fish:
		_draw_fish(img)
		return ImageTexture.create_from_image(img)
	_draw_log_stack(img)
	return ImageTexture.create_from_image(img)


## One pyramid pile of six logs (3-2-1) seen end-on, with a soft shadow under
## it. Each log has a dark outline, a bark band with bark lines, pale end grain
## with a darker growth ring and a centre dot. Tone varies by log index only.
func _draw_log_stack(img: Image) -> void:
	for y in range(28, 32):
		for x in range(1, 31):
			var dx: float = (float(x) - 15.5) / 15.0
			var dy: float = (float(y) - 29.5) / 2.5
			if dx * dx + dy * dy <= 1.0:
				_put(img, x, y, Color(0, 0, 0, 0.28))
	var centres: Array[Vector2i] = [
		Vector2i(6, 24), Vector2i(16, 24), Vector2i(26, 24),
		Vector2i(11, 15), Vector2i(21, 15), Vector2i(16, 6)]
	for i in centres.size():
		_draw_log_end(img, centres[i], 5.0, i)


func _draw_log_end(img: Image, c: Vector2i, r: float, index: int) -> void:
	var shade: float = float(index % 3) * 0.06 - 0.06
	var edge := Color("3b210d")
	var bark := Color("8e5a2c").lightened(shade)
	var bark_line := Color("5e3817")
	var grain := Color("e6bf80").lightened(shade * 0.7)
	var ring := Color("b98648")
	var reach: int = ceili(r)
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var d: float = Vector2(dx, dy).length()
			if d > r:
				continue
			var col: Color = grain
			if d > r - 1.0:
				col = edge
			elif d > r - 2.2:
				# Bark band; darker flecks break it up, placed by index.
				col = bark_line if posmod(dx * 3 + dy * 5 + index, 4) == 0 else bark
			elif d > r * 0.5 - 0.5 and d <= r * 0.5 + 0.5:
				col = ring
			_put(img, c.x + dx, c.y + dy, col)
	_put(img, c.x, c.y, ring)
	_put(img, c.x + (1 if index % 2 == 0 else -1), c.y + 1, ring)


## Silvery fish pointing left on a transparent background: an ellipse body and
## a triangle tail, a darker outline around it and a dark eye.
func _draw_fish(img: Image) -> void:
	var silver := Color("cfd8de")
	var outline := Color("33414c")
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			if not _in_fish(x, y):
				continue
			var rim: bool = not (_in_fish(x - 1, y) and _in_fish(x + 1, y)
					and _in_fish(x, y - 1) and _in_fish(x, y + 1))
			_put(img, x, y, outline if rim else silver)
	_put(img, 10, 14, outline)
	_put(img, 11, 14, outline)


func _in_fish(x: int, y: int) -> bool:
	var dx: float = (float(x) - 14.0) / 7.5
	var dy: float = (float(y) - 16.0) / 5.5
	if dx * dx + dy * dy <= 1.0:
		return true
	return x >= 21 and x < 27 and absi(y - 16) <= x - 20


func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)
