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


func test_wood_pile_is_one_pyramid_with_a_shadow_and_is_deterministic() -> void:
	var img: Image = _art.crate_texture("wood").get_image()
	# Top log centre, bottom row centres and the corner stay as expected.
	assert_gt(img.get_pixel(16, 6).a, 0.9)
	assert_gt(img.get_pixel(6, 24).a, 0.9)
	assert_gt(img.get_pixel(26, 24).a, 0.9)
	assert_eq(img.get_pixel(0, 0).a, 0.0)
	# Soft translucent shadow below the pile.
	var shadow: Color = img.get_pixel(16, 30)
	assert_gt(shadow.a, 0.0)
	assert_lt(shadow.a, 0.9)
	var again: Image = VoyageArt.new().crate_texture("wood").get_image()
	assert_eq(again.get_data(), img.get_data())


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
