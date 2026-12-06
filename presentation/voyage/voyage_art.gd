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
## Side of the log pile texture, in pixels.
const LOG_TEX_PX: int = 64

var _cache: Dictionary = {}


func ship_texture(slot: int) -> Texture2D:
	return _load(PACK + "Ships/ship (%d).png" % SHIP_NUMBERS[_slot(slot)])


func wreck_texture() -> Texture2D:
	return _load(PACK + "Ships/ship (%d).png" % WRECK_SHIP_NUMBER)


## A 32 px crate drawn in code (the pack has none; its wood parts are planks):
## a wooden crate for "wood" (and any other kind), a silvery fish for "fish".
## Beach wood is drawn as `log_texture`, not as a crate.
func crate_texture(kind: String) -> Texture2D:
	var key: String = "crate_fish" if kind == "fish" else "crate_wood"
	if not _cache.has(key):
		_cache[key] = _make_crate_texture(kind == "fish")
	return _cache[key]


## A pile of logs (beach wood and the wood HUD icon); crates are separate.
func log_texture() -> Texture2D:
	if not _cache.has("logs"):
		_cache["logs"] = _make_log_texture()
	return _cache["logs"]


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
	else:
		_draw_wooden_crate(img)
	return ImageTexture.create_from_image(img)


## A wooden crate: dark frame, light planks and a cross brace.
func _draw_wooden_crate(img: Image) -> void:
	var size: int = img.get_width()
	var body := Color("b27a3e")
	var edge := Color("5e3a17")
	img.fill_rect(Rect2i(2, 2, size - 4, size - 4), edge)
	img.fill_rect(Rect2i(4, 4, size - 8, size - 8), body)
	for i in range(4, size - 4):
		_put(img, i, i, edge)
		_put(img, size - 1 - i, i, edge)


## The beach-wood pile: six logs (3-2-1) seen end-on on a 64 px texture.
func _make_log_texture() -> Texture2D:
	var img: Image = Image.create(LOG_TEX_PX, LOG_TEX_PX, false, Image.FORMAT_RGBA8)
	_draw_log_stack(img)
	return ImageTexture.create_from_image(img)


## One pyramid pile of six logs (3-2-1) seen end-on, with a soft shadow on the
## sand. Each log differs in tone, size and how far its cut end is recessed
## (uneven lengths), so the pile does not look machine-made. Index-based only.
func _draw_log_stack(img: Image) -> void:
	for y in range(54, 64):
		for x in range(2, 62):
			var dx: float = (float(x) - 31.5) / 30.0
			var dy: float = (float(y) - 58.5) / 5.0
			if dx * dx + dy * dy <= 1.0:
				_put(img, x, y, Color(0, 0, 0, 0.26))
	var centres: Array[Vector2i] = [
		Vector2i(32, 14),
		Vector2i(21, 31), Vector2i(43, 31),
		Vector2i(11, 47), Vector2i(32, 47), Vector2i(53, 47)]
	var radii: Array[float] = [10.5, 10.0, 10.5, 9.5, 10.5, 10.0]
	for i in centres.size():
		_draw_log_end(img, centres[i], radii[i], i)


## One log end: bark rim with radial bark lines (thicker where the end is
## recessed), pale end grain with two growth rings, a centre dot and a crack.
func _draw_log_end(img: Image, c: Vector2i, r: float, index: int) -> void:
	var shade: float = float(index % 3) * 0.09 - 0.09
	var edge := Color("33200d")
	var bark := Color("86552a").lightened(shade)
	var bark_line := Color("55341a").lightened(shade * 0.5)
	var grain := Color("e8c486").lightened(shade * 0.8)
	var ring := Color("b4803f")
	var ring_dark := Color("94652f")
	# The cut end sits off-centre towards the upper left by 1-2 px per log.
	var recess := Vector2(-1.0 - float(index % 2), -1.0 - float(index % 3) * 0.5)
	var reach: int = ceili(r)
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var p := Vector2(dx, dy)
			var d: float = p.length()
			if d > r:
				continue
			var col: Color = bark
			if d > r - 1.0:
				col = edge
			else:
				var dq: float = (p - recess).length()
				if dq < r - 3.0:
					col = grain
					if absf(dq - (r - 3.0) * 0.45) < 0.6:
						col = ring
					elif absf(dq - (r - 3.0) * 0.8) < 0.5:
						col = ring_dark
				else:
					var ang: int = int(floorf((atan2(p.y, p.x) + PI) / TAU * 24.0))
					if posmod(ang + index, 3) == 0 and d < r - 1.5:
						col = bark_line
			_put(img, c.x + dx, c.y + dy, col)
	var centre: Vector2i = c + Vector2i(int(recess.x), int(recess.y))
	_put(img, centre.x, centre.y, ring_dark)
	for k in range(1, 4):
		_put(img, centre.x + k, centre.y + (k >> 1), ring_dark)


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
