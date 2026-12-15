extends GutTest
## Every building type and level draws without error; types have distinct
## wall colours.


class Probe:
	extends Node2D
	var id: String = ""
	var level: int = 1

	func _draw() -> void:
		HarbourBuildingArt.draw(self, id, level, Vector2(50.0, 50.0))


func test_every_building_has_a_distinct_body_colour() -> void:
	var seen: Dictionary = {}
	for id: String in BuildingData.IDS:
		assert_true(HarbourBuildingArt.BODY.has(id), id)
		seen[HarbourBuildingArt.BODY[id]] = true
	assert_eq(seen.size(), BuildingData.IDS.size())


func test_every_type_and_level_draws_in_a_viewport() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(100, 100)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child_autofree(vp)
	for id: String in BuildingData.IDS:
		for level: int in range(1, BuildingData.max_level(id) + 1):
			var p := Probe.new()
			p.id = id
			p.level = level
			vp.add_child(p)
			await wait_process_frames(1)
			assert_true(p.is_inside_tree(), "%s %d" % [id, level])
			p.queue_free()


func test_unknown_id_and_out_of_range_level_do_not_crash() -> void:
	var vp := SubViewport.new()
	add_child_autofree(vp)
	var p := Probe.new()
	p.id = "unknown"
	p.level = 9
	vp.add_child(p)
	await wait_process_frames(1)
	assert_true(p.is_inside_tree())
