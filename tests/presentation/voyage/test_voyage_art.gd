extends GutTest
## VoyageArt hands out loaded textures for every slot.

var _art: VoyageArt


func before_each() -> void:
	_art = VoyageArt.new()


func test_every_slot_has_a_ship_and_a_flag_texture() -> void:
	for slot in 4:
		assert_not_null(_art.ship_texture(slot), "ship %d" % slot)
		assert_not_null(_art.flag_texture(slot), "flag %d" % slot)


func test_slots_have_different_ships() -> void:
	assert_ne(_art.ship_texture(0), _art.ship_texture(1))
	assert_ne(_art.ship_texture(2), _art.ship_texture(3))


func test_other_textures_load() -> void:
	assert_not_null(_art.wreck_texture())
	assert_not_null(_art.crate_texture("wood"))
	assert_not_null(_art.crate_texture("fish"))
	assert_not_null(_art.treasure_texture())
	assert_not_null(_art.cannonball_texture())


func test_crate_kinds_look_different_and_are_about_half_a_tile() -> void:
	var wood: Texture2D = _art.crate_texture("wood")
	var fish: Texture2D = _art.crate_texture("fish")
	assert_ne(wood, fish)
	assert_ne(wood.get_image().get_pixel(16, 20), fish.get_image().get_pixel(16, 20))
	assert_eq(wood.get_width(), ViewConstants.TILE_PX / 2)


func test_wood_crate_is_a_solid_box_not_a_log_pile() -> void:
	var img: Image = _art.crate_texture("wood").get_image()
	assert_ne(_art.crate_texture("wood"), _art.log_texture())
	assert_gt(img.get_pixel(3, 3).a, 0.9)
	assert_gt(img.get_pixel(28, 28).a, 0.9)
	assert_eq(img.get_pixel(0, 0).a, 0.0)


func test_log_pile_is_one_pyramid_with_a_shadow_and_is_deterministic() -> void:
	var tex: Texture2D = _art.log_texture()
	assert_eq(tex.get_width(), VoyageArt.LOG_TEX_PX)
	var img: Image = tex.get_image()
	assert_gt(img.get_pixel(32, 14).a, 0.9)
	assert_gt(img.get_pixel(11, 47).a, 0.9)
	assert_gt(img.get_pixel(53, 47).a, 0.9)
	assert_eq(img.get_pixel(0, 0).a, 0.0)
	# Soft translucent shadow below the pile.
	var shadow: Color = img.get_pixel(32, 62)
	assert_gt(shadow.a, 0.0)
	assert_lt(shadow.a, 0.9)
	var again: Image = VoyageArt.new().log_texture().get_image()
	assert_eq(again.get_data(), img.get_data())


func test_logs_show_pale_end_grain_inside_darker_bark() -> void:
	var img: Image = _art.log_texture().get_image()
	var grain: Color = img.get_pixel(30, 13)
	var bark: Color = img.get_pixel(32, 5)
	assert_gt(grain.get_luminance(), bark.get_luminance())


func test_textures_are_loaded_once() -> void:
	assert_same(_art.ship_texture(0), _art.ship_texture(0))
	assert_same(_art.treasure_texture(), _art.treasure_texture())


func test_ship_scale_makes_the_ship_about_one_and_a_fifth_tiles_long() -> void:
	var tex: Texture2D = _art.ship_texture(0)
	var length_tiles: float = tex.get_height() * ViewConstants.SHIP_SCALE / ViewConstants.TILE_PX
	assert_almost_eq(length_tiles, 1.2, 0.02)


func test_fish_texture_is_silvery_with_a_darker_outline_and_no_box() -> void:
	var img: Image = _art.crate_texture("fish").get_image()
	assert_eq(img.get_pixel(1, 1).a, 0.0)
	var body: Color = img.get_pixel(15, 16)
	var rim: Color = img.get_pixel(7, 16)
	assert_gt(body.a, 0.0)
	assert_gt(body.get_luminance(), rim.get_luminance())
