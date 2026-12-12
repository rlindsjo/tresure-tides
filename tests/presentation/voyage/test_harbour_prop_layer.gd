extends GutTest
## HarbourPropLayer builds sprites for harbour islands only, and the art and
## animation helpers behave.


func _voyage() -> Voyage:
	return Voyage.create(MapGenerator.generate(14, 4), 1, 300.0,
		[ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP] as Array[int])


func test_every_prop_kind_has_a_texture_of_its_declared_size() -> void:
	var art := HarbourPropArt.new()
	for kind: String in HarbourPropArt.SIZES:
		var tex: Texture2D = art.texture(kind)
		assert_eq(Vector2i(tex.get_width(), tex.get_height()), HarbourPropArt.SIZES[kind], kind)
		assert_same(art.texture(kind), tex, "cached")


func test_layer_draws_props_for_each_harbour_island_and_none_for_plain_ones() -> void:
	var v: Voyage = _voyage()
	var layer := HarbourPropLayer.new()
	add_child_autofree(layer)
	layer.bind(v.get_state())
	var harbours: int = 0
	for isl: IslandSite in v.get_state().map.islands:
		if isl.harbour:
			harbours += 1
			assert_true(layer.plans.has(isl.id))
		else:
			assert_false(layer.plans.has(isl.id))
	assert_gt(harbours, 0)
	assert_gt(layer.sprite_count, harbours * 2)
	assert_eq(layer.get_child_count(), layer.sprite_count)


func test_layer_sits_above_terrain_and_below_the_loot() -> void:
	var layer := HarbourPropLayer.new()
	add_child_autofree(layer)
	layer.bind(_voyage().get_state())
	assert_lt(layer.z_index, ViewConstants.Z_LOOT)
	assert_gt(layer.z_index, ViewConstants.Z_TERRAIN)


func test_buoy_bob_is_small_and_oscillates() -> void:
	var lo: float = 0.0
	var hi: float = 0.0
	for i in 200:
		var b: float = HarbourPropLayer.buoy_bob(float(i) * 0.05, 0.4)
		lo = minf(lo, b)
		hi = maxf(hi, b)
	assert_lte(hi, HarbourPropLayer.BUOY_BOB_TILES + 0.0001)
	assert_lt(lo, 0.0)
	assert_gt(hi, 0.0)


func test_hammer_swings_up_and_rests() -> void:
	var lo: float = 9.0
	var hi: float = 0.0
	for i in 200:
		var a: float = HarbourPropLayer.hammer_angle(float(i) * 0.02, 0.0)
		lo = minf(lo, a)
		hi = maxf(hi, a)
	assert_eq(lo, 0.0)
	assert_lte(hi, HarbourPropLayer.HAMMER_SWING_RAD + 0.0001)
	assert_gt(hi, 0.3)


func test_voyage_view_has_the_prop_layer_below_the_loot_layer() -> void:
	var runner := VoyageRunner.new()
	add_child_autofree(runner)
	runner.setup(_voyage())
	var view := VoyageView.new()
	add_child_autofree(view)
	view.setup(runner, VoyageArt.new())
	var props: Node = view.get_node("HarbourProps")
	var loot: Node = null
	for child: Node in view.get_children():
		if child is LootLayer:
			loot = child
	assert_not_null(loot)
	assert_lt(props.get_index(), loot.get_index())
