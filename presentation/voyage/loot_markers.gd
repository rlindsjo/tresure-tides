class_name LootMarkers
extends RefCounted
## Small textures drawn in code for the loot layer: the neutral marker for an
## unclaimed island and the pier under a home dock flag.

var _neutral: Texture2D
var _pier: Texture2D


## A pale ring with a dark inner edge: "this island can be claimed".
func neutral_texture() -> Texture2D:
	if _neutral == null:
		var size: int = 24
		var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
		var c := Vector2(size - 1, size - 1) * 0.5
		for y in size:
			for x in size:
				var d: float = Vector2(x, y).distance_to(c)
				if d <= 11.0 and d > 8.0:
					img.set_pixel(x, y, Color("f4f1e6"))
				elif d <= 8.0 and d > 6.0:
					img.set_pixel(x, y, Color("7a7a7a"))
		_neutral = ImageTexture.create_from_image(img)
	return _neutral


## Brown planks seen from above.
func pier_texture() -> Texture2D:
	if _pier == null:
		var img: Image = Image.create(32, 20, false, Image.FORMAT_RGBA8)
		for y in 20:
			for x in 32:
				var plank: bool = (x % 8) != 0
				img.set_pixel(x, y, Color("9a6b3a") if plank else Color("5e3f1f"))
		_pier = ImageTexture.create_from_image(img)
	return _pier
