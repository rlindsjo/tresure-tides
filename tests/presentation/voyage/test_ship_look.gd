extends GutTest
## The player's flag and sail colour on their ship in a voyage.

const SLOOP: int = ShipClass.Kind.SLOOP

var _art := VoyageArt.new()


func _setup() -> VoyageRunner:
	var rows: Array[String] = SimHelpers.empty_sea(30, 3)
	var v: Voyage = SimHelpers.voyage(rows, [Vector2i(1, 1), Vector2i(28, 1)] as Array[Vector2i],
		[SLOOP, SLOOP] as Array[int])
	var r := VoyageRunner.new()
	add_child_autofree(r)
	r.setup(v)
	return r


func _view(r: VoyageRunner, captain_id: int, look: Dictionary) -> ShipView:
	var sv := ShipView.new()
	add_child_autofree(sv)
	sv.setup(r, _art, r.voyage.get_state().first_ship_of(captain_id).id, look)
	return sv


func _rival(r: VoyageRunner) -> int:
	return r.voyage.get_state().captain_for_slot(1).id


func _body(sv: ShipView) -> Sprite2D:
	return sv.find_children("*", "Sprite2D", true, false)[0]


func test_the_players_cosmetics_show_on_their_ship_only() -> void:
	var r := _setup()
	var look: Dictionary = {"flag": "black_flag", "sail": "blue_sail"}
	var own: ShipView = _view(r, r.player_captain_id, look)
	var rival: ShipView = _view(r, _rival(r), look)
	assert_not_null(own.find_child("Pennant", true, false))
	assert_not_null(_body(own).material)
	assert_null(rival.find_child("Pennant", true, false))
	assert_null(_body(rival).material)


func test_default_cosmetics_leave_the_ship_as_it_was() -> void:
	var r := _setup()
	var own: ShipView = _view(r, r.player_captain_id,
			{"flag": CosmeticData.DEFAULT_FLAG, "sail": CosmeticData.DEFAULT_SAIL})
	assert_null(own.find_child("Pennant", true, false))
	assert_null(_body(own).material)
	var none: ShipView = _view(r, r.player_captain_id, {})
	assert_null(_body(none).material)


func test_the_sail_tint_uses_the_chosen_colour() -> void:
	var r := _setup()
	var own: ShipView = _view(r, r.player_captain_id, {"sail": "gold_sail"})
	var mat: ShaderMaterial = _body(own).material
	assert_eq(mat.get_shader_parameter("sail"), CosmeticLook.COLORS["gold"])
