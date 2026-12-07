extends GutTest


func test_one_splat_per_layer_with_its_shooter() -> void:
	var layers: Array[int] = [3, 4, 3, 5]
	var s: Array[Dictionary] = PaintMask.splats(7, layers)
	assert_eq(s.size(), 4)
	for i: int in 4:
		assert_eq(s[i]["captain_id"], layers[i])


func test_splats_are_deterministic_and_inside_the_hull_area() -> void:
	var layers: Array[int] = []
	for i: int in 20:
		layers.append(i % 3)
	var a: Array[Dictionary] = PaintMask.splats(9, layers)
	var b: Array[Dictionary] = PaintMask.splats(9, layers)
	assert_eq(a, b)
	for sp: Dictionary in a:
		var uv: Vector2 = sp["uv"]
		assert_between(uv.x, PaintMask.HULL_X.x, PaintMask.HULL_X.y)
		assert_between(uv.y, PaintMask.HULL_Y.x, PaintMask.HULL_Y.y)


func test_colours_equal_distinct_shooters() -> void:
	var layers: Array[int] = [3, 4, 3, 5, 4]
	var colours: Dictionary = {}
	for sp: Dictionary in PaintMask.splats(1, layers):
		colours[sp["captain_id"]] = true
	assert_eq(colours.size(), PaintMask.distinct_shooters(layers).size())
	assert_eq(PaintMask.distinct_shooters(layers), [3, 4, 5] as Array[int])


func test_dissolve_threshold_mapping() -> void:
	assert_eq(PaintMask.dissolve_threshold(0), 0.0)
	assert_eq(PaintMask.dissolve_threshold(100), 1.0)
	assert_almost_eq(PaintMask.dissolve_threshold(5), 0.335, 0.0001)
	assert_almost_eq(PaintMask.dissolve_threshold(50), 0.65, 0.0001)
	var last: float = -1.0
	for c: int in range(0, 101, 5):
		var t: float = PaintMask.dissolve_threshold(c)
		assert_gte(t, last)
		last = t
	assert_eq(PaintMask.dissolve_threshold(-10), 0.0)
	assert_eq(PaintMask.dissolve_threshold(150), 1.0)


func test_image_shows_each_shooter_colour_and_nothing_without_layers() -> void:
	var colour_of: Callable = func(cid: int) -> Color:
		return Color.RED if cid == 1 else Color.BLUE
	var empty: Image = PaintMask.build_image(2, [] as Array[int], colour_of)
	assert_eq(empty.get_size(), Vector2i(PaintMask.SIZE, PaintMask.SIZE))
	var any_alpha: bool = false
	for y: int in PaintMask.SIZE:
		for x: int in PaintMask.SIZE:
			if empty.get_pixel(x, y).a > 0.0:
				any_alpha = true
	assert_false(any_alpha)
	var layers: Array[int] = [1]
	var img: Image = PaintMask.build_image(2, layers, colour_of)
	var uv: Vector2 = PaintMask.splat_uv(2, 0)
	var c: Color = img.get_pixel(int(uv.x * PaintMask.SIZE), int(uv.y * PaintMask.SIZE))
	assert_eq(c.a, 1.0)
	assert_eq(c, Color.RED)
