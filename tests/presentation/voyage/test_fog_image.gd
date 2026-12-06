extends GutTest
## FogImage: alpha per cell, margin, and upload only when the fog changed.

const FOGGED: int = 255  # opaque


func _alpha(bytes: PackedByteArray, w: int, x: int, y: int) -> int:
	return bytes[(y * w + x) * 4 + 3]


func test_revealed_cells_are_clear_and_unrevealed_are_dark() -> void:
	var fog := PackedByteArray([1, 0, 0, 1])
	var b: PackedByteArray = FogImage.bytes_for(fog, 2, 2)
	assert_eq(b.size(), 16)
	assert_eq(_alpha(b, 2, 0, 0), 0)
	assert_eq(_alpha(b, 2, 1, 0), FOGGED)
	assert_eq(_alpha(b, 2, 0, 1), FOGGED)
	assert_eq(_alpha(b, 2, 1, 1), 0)


func test_fog_colour_is_black() -> void:
	var b: PackedByteArray = FogImage.bytes_for(PackedByteArray([0]), 1, 1)
	assert_eq([b[0], b[1], b[2]], [0, 0, 0])


func test_fog_colour_follows_the_given_colour() -> void:
	var b: PackedByteArray = FogImage.bytes_for(PackedByteArray([0]), 1, 1, 0, Color("8fa3b3"))
	assert_eq([b[0], b[1], b[2], b[3]], [0x8f, 0xa3, 0xb3, 255])


func test_margin_is_fully_fogged_and_offsets_the_map() -> void:
	var b: PackedByteArray = FogImage.bytes_for(PackedByteArray([1]), 1, 1, 2)
	assert_eq(b.size(), 5 * 5 * 4)
	assert_eq(_alpha(b, 5, 2, 2), 0)
	assert_eq(_alpha(b, 5, 0, 0), FOGGED)
	assert_eq(_alpha(b, 5, 2, 1), FOGGED)
	assert_eq(_alpha(b, 5, 4, 4), FOGGED)


func test_refresh_uploads_first_time_then_only_on_change() -> void:
	var f := FogImage.new(2, 1, 0)
	var fog := PackedByteArray([0, 0])
	assert_true(f.refresh(fog))
	assert_false(f.refresh(fog.duplicate()))
	assert_false(f.refresh(PackedByteArray([0, 0])))
	assert_eq(f.upload_count, 1)
	assert_true(f.refresh(PackedByteArray([1, 0])))
	assert_eq(f.upload_count, 2)


func test_image_matches_bytes_after_refresh() -> void:
	var f := FogImage.new(2, 1, 1)
	f.refresh(PackedByteArray([1, 0]))
	assert_eq(f.image.get_size(), Vector2i(4, 3))
	assert_eq(f.image.get_pixel(1, 1).a8, 0)
	assert_eq(f.image.get_pixel(2, 1).a8, FOGGED)
	assert_eq(f.texture.get_width(), 4)


func test_texture_is_updated_in_place() -> void:
	var f := FogImage.new(1, 1, 0)
	f.refresh(PackedByteArray([0]))
	var tex: ImageTexture = f.texture
	f.refresh(PackedByteArray([1]))
	assert_same(f.texture, tex)
	assert_eq(f.image.get_pixel(0, 0).a8, 0)


func test_layer_uploads_only_when_the_player_fog_changes() -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(30, 3),
		[Vector2i(1, 1)] as Array[Vector2i], [ShipClass.Kind.SLOOP] as Array[int])
	var runner := VoyageRunner.new()
	add_child_autofree(runner)
	runner.setup(v)
	var layer := FogLayer.new()
	add_child_autofree(layer)
	layer.bind(runner)
	assert_eq(layer.fog_image.upload_count, 1)
	runner.step_once()  # ship has not moved: fog unchanged
	assert_eq(layer.fog_image.upload_count, 1)
	var player: Captain = v.get_state().captain_for_slot(0)
	player.fog[20] = 1
	runner.step_once()
	assert_eq(layer.fog_image.upload_count, 2)


func _bound_layer() -> FogLayer:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(30, 3),
		[Vector2i(1, 1)] as Array[Vector2i], [ShipClass.Kind.SLOOP] as Array[int])
	var runner := VoyageRunner.new()
	add_child_autofree(runner)
	runner.setup(v)
	var layer := FogLayer.new()
	add_child_autofree(layer)
	layer.bind(runner)
	return layer


func test_fog_sprite_uses_the_rounding_shader() -> void:
	var mat: ShaderMaterial = _bound_layer().sprite().material as ShaderMaterial
	assert_not_null(mat)
	assert_not_null(mat.shader)


func test_fog_shader_is_fog_gdshader_with_a_narrow_edge() -> void:
	var mat: ShaderMaterial = _bound_layer().sprite().material as ShaderMaterial
	assert_eq(mat.shader.resource_path, "res://presentation/voyage/fog.gdshader")
	assert_almost_eq(float(mat.get_shader_parameter("blur_radius")), 0.9, 0.001)
	assert_almost_eq(float(mat.get_shader_parameter("edge_low")), 0.40, 0.001)
	assert_almost_eq(float(mat.get_shader_parameter("edge_high")), 0.60, 0.001)
