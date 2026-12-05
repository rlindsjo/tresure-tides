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
	assert_true(mat.shader.code.contains("smoothstep"))


func test_fog_shader_defaults_are_a_narrow_edge() -> void:
	var shader: Shader = (_bound_layer().sprite().material as ShaderMaterial).shader
	var names: Array[String] = []
	for u: Dictionary in shader.get_shader_uniform_list():
		names.append(str(u["name"]))
	assert_eq(names, ["blur_radius", "edge_low", "edge_high"] as Array[String])
	var code: String = shader.code
	assert_true(code.contains("blur_radius : hint_range(0.0, 2.0) = 0.9"))
	assert_true(code.contains("edge_low : hint_range(0.0, 1.0) = 0.40"))
	assert_true(code.contains("edge_high : hint_range(0.0, 1.0) = 0.60"))
