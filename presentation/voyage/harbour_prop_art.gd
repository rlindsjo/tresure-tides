class_name HarbourPropArt
extends RefCounted
## Cartoon harbour props drawn in code (dark outline, flat colours, like the
## pier): hut, lantern, barrels, signpost, buoy, shipyard slip with a hull on
## stocks, and the hammer. Each texture is made once.

const OUTLINE: Color = Color("3b2a1a")
const WOOD: Color = Color("9a6b3a")
const WOOD_DARK: Color = Color("5e3f1f")
const SIZES: Dictionary = {
	"hut": Vector2i(32, 32), "lantern": Vector2i(16, 32), "barrels": Vector2i(32, 24),
	"signpost": Vector2i(24, 32), "buoy": Vector2i(14, 14), "shipyard": Vector2i(64, 40),
	"hammer": Vector2i(10, 14),
}

var _cache: Dictionary = {}


func texture(kind: String) -> Texture2D:
	if not _cache.has(kind):
		var size: Vector2i = SIZES[kind]
		var img: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		call("_draw_" + kind, img)
		_cache[kind] = ImageTexture.create_from_image(img)
	return _cache[kind]


static func _box(img: Image, rect: Rect2i, fill: Color) -> void:
	img.fill_rect(rect, OUTLINE)
	img.fill_rect(rect.grow(-1), fill)


func _draw_hut(img: Image) -> void:
	_box(img, Rect2i(5, 14, 22, 16), Color("c99a5b"))
	_box(img, Rect2i(13, 20, 6, 10), WOOD_DARK)
	for i in 8:
		_box(img, Rect2i(2 + i, 6 + i, 28 - 2 * i, 3), Color("b8452f"))
	_box(img, Rect2i(8, 17, 4, 4), Color("f3dd7a"))


func _draw_lantern(img: Image) -> void:
	_box(img, Rect2i(6, 12, 4, 19), WOOD_DARK)
	_box(img, Rect2i(3, 2, 10, 11), Color("f6c945"))
	img.fill_rect(Rect2i(5, 4, 6, 7), Color("fff3a8"))


func _draw_barrels(img: Image) -> void:
	for x: int in [3, 17]:
		_box(img, Rect2i(x, 6, 12, 16), WOOD)
		img.fill_rect(Rect2i(x + 1, 10, 10, 2), WOOD_DARK)
		img.fill_rect(Rect2i(x + 1, 16, 10, 2), WOOD_DARK)


func _draw_signpost(img: Image) -> void:
	_box(img, Rect2i(10, 8, 4, 22), WOOD_DARK)
	_box(img, Rect2i(2, 4, 18, 8), Color("c99a5b"))
	_box(img, Rect2i(6, 14, 16, 7), Color("c99a5b"))


func _draw_buoy(img: Image) -> void:
	_box(img, Rect2i(2, 3, 10, 9), Color("e8e4d8"))
	img.fill_rect(Rect2i(3, 6, 8, 3), Color("d33a2c"))
	_box(img, Rect2i(6, 0, 2, 4), OUTLINE)


## A slip of planks with a hull on stocks and a mast stump.
func _draw_shipyard(img: Image) -> void:
	_box(img, Rect2i(2, 22, 60, 16), WOOD)
	for x in range(6, 60, 8):
		img.fill_rect(Rect2i(x, 23, 2, 14), WOOD_DARK)
	for i in 8:
		_box(img, Rect2i(10 + i, 10 + i, 44 - 2 * i, 3), Color("7a4f2b"))
	for x in range(18, 48, 6):
		img.fill_rect(Rect2i(x, 12, 2, 8), Color("e0b878"))
	_box(img, Rect2i(48, 2, 3, 12), WOOD_DARK)


func _draw_hammer(img: Image) -> void:
	_box(img, Rect2i(4, 4, 2, 10), WOOD_DARK)
	_box(img, Rect2i(0, 0, 10, 5), Color("8a8f98"))
