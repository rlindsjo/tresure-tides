class_name LootMarkers
extends RefCounted
## Textures drawn in code for the loot layer: pennant flags on a pole (slot
## colours, and white/grey for an unclaimed island) and the pier under a home
## dock flag. Flags are FLAG_W x FLAG_H px with the pole foot at the bottom centre.

const FLAG_W: int = 28
const FLAG_H: int = 56
const POLE_X: int = 6
const PIER_W: int = 32
const PIER_H: int = 12
const NEUTRAL_COLOR: Color = Color("f4f1e6")

var _flags: Dictionary = {}
var _pier: Texture2D


## Pennant flag for a captain slot.
func flag_texture(slot: int) -> Texture2D:
	return _flag(ViewConstants.slot_color(slot), "slot%d" % posmod(slot, 4))


## White pennant: "free to claim".
func neutral_texture() -> Texture2D:
	return _flag(NEUTRAL_COLOR, "neutral")


func _flag(colour: Color, key: String) -> Texture2D:
	if not _flags.has(key):
		_flags[key] = _draw_flag(colour)
	return _flags[key]


func _draw_flag(colour: Color) -> Texture2D:
	var img: Image = Image.create(FLAG_W, FLAG_H, false, Image.FORMAT_RGBA8)
	var pole := Color("3b2a1a")
	var edge: Color = colour.darkened(0.55)
	for y in FLAG_H:
		for x in range(POLE_X - 1, POLE_X + 2):
			img.set_pixel(x, y, pole)
	# Triangular pennant at the top: full height at the pole, point on the right.
	var pennant_h: int = 24
	for y in pennant_h:
		var half: float = float(pennant_h) * 0.5
		var span: int = int((1.0 - absf(float(y) - half + 0.5) / half) * float(FLAG_W - POLE_X - 3))
		for x in range(POLE_X + 2, POLE_X + 2 + span):
			var rim: bool = x >= POLE_X + 2 + span - 2 or y < 2 or y >= pennant_h - 2
			img.set_pixel(x, y + 1, edge if rim else colour)
	return ImageTexture.create_from_image(img)


## One piece of the home pier: brown planks seen from above. The pier is two of
## these in a row, running up the screen onto the beach.
func pier_texture() -> Texture2D:
	if _pier == null:
		var img: Image = Image.create(PIER_W, PIER_H, false, Image.FORMAT_RGBA8)
		for y in PIER_H:
			for x in PIER_W:
				img.set_pixel(x, y, Color("9a6b3a") if (x % 8) != 0 else Color("5e3f1f"))
		_pier = ImageTexture.create_from_image(img)
	return _pier
