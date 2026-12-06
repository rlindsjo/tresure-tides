extends GutTest
## FogStyle: name parsing and the colour of each style.


func after_each() -> void:
	FogStyle.current = FogStyle.DEFAULT


func test_parse_reads_each_style_name_in_any_case() -> void:
	assert_eq(FogStyle.parse("mist"), FogStyle.Kind.MIST)
	assert_eq(FogStyle.parse("Chart"), FogStyle.Kind.CHART)
	assert_eq(FogStyle.parse("STORM"), FogStyle.Kind.STORM)


func test_parse_of_an_unknown_name_is_minus_one() -> void:
	assert_eq(FogStyle.parse("pink"), -1)


func test_default_is_sea_mist() -> void:
	assert_eq(FogStyle.DEFAULT, FogStyle.Kind.MIST)


func test_every_style_has_an_opaque_colour_and_a_noise_strength() -> void:
	for kind: int in FogStyle.Kind.values():
		assert_eq(FogStyle.color_of(kind as FogStyle.Kind).a, 1.0)
		assert_true(FogStyle.noise_of(kind as FogStyle.Kind) >= 0.0)


func test_styles_have_distinct_colours() -> void:
	assert_ne(FogStyle.color_of(FogStyle.Kind.MIST), FogStyle.color_of(FogStyle.Kind.CHART))
	assert_ne(FogStyle.color_of(FogStyle.Kind.MIST), FogStyle.color_of(FogStyle.Kind.STORM))


func test_fog_layer_material_uses_the_current_style_colour() -> void:
	FogStyle.current = FogStyle.Kind.STORM
	var layer := FogLayer.new()
	add_child_autofree(layer)
	var runner := VoyageRunner.new()
	add_child_autofree(runner)
	runner.setup(SimHelpers.voyage(SimHelpers.empty_sea(30, 3),
		[Vector2i(1, 1)] as Array[Vector2i], [ShipClass.Kind.SLOOP] as Array[int]))
	layer.bind(runner)
	var mat := layer.sprite().material as ShaderMaterial
	var c: Color = mat.get_shader_parameter("fog_color")
	assert_eq(c.to_html(false), "2e3b4e")
	assert_eq(mat.get_shader_parameter("noise_amount"), FogStyle.noise_of(FogStyle.Kind.STORM))


func test_hud_buttons_use_the_panel_fill_and_border() -> void:
	var button := Button.new()
	add_child_autofree(button)
	PanelStyle.style_button(button)
	var normal := button.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(normal.bg_color, PanelStyle.FILL)
	assert_eq(normal.border_color, PanelStyle.BORDER)
	var hover := button.get_theme_stylebox("hover") as StyleBoxFlat
	assert_ne(hover.bg_color, PanelStyle.FILL)
	var pressed := button.get_theme_stylebox("pressed") as StyleBoxFlat
	assert_lt(pressed.bg_color.get_luminance(), PanelStyle.FILL.get_luminance())
	assert_true(button.get_theme_stylebox("focus") is StyleBoxEmpty)
