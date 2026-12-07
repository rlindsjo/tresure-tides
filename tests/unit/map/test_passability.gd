extends GutTest


func test_open_for_sea_and_closed_for_land_and_off_map() -> void:
	var m: SeaMap = MapFixtures.from_rows(["..#", "#.."] as Array[String])
	assert_true(Passability.is_open(m, Vector2i(0, 0)))
	assert_false(Passability.is_open(m, Vector2i(2, 0)))
	assert_false(Passability.is_open(m, Vector2i(0, 1)))
	assert_false(Passability.is_open(m, Vector2i(-1, 0)))
	assert_false(Passability.is_open(m, Vector2i(3, 1)))
	assert_false(Passability.is_open(m, Vector2i(0, 2)))


func test_nav_grid_and_passability_agree_on_every_cell_of_a_generated_map() -> void:
	var m: SeaMap = MapGenerator.generate(3, 4)
	assert_not_null(m)
	var nav := NavGrid.new(m)
	var mismatches: int = 0
	for y: int in range(-1, m.height + 1):
		for x: int in range(-1, m.width + 1):
			var cell := Vector2i(x, y)
			if nav.is_sailable(cell) != Passability.is_open(m, cell):
				mismatches += 1
	assert_eq(mismatches, 0)
