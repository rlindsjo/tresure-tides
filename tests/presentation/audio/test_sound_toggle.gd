extends GutTest
## The "Sound" button on the start panel, alone and inside Main.

var _dir: String = ""


func after_each() -> void:
	if _dir == "":
		return
	var d := DirAccess.open(_dir)
	if d != null:
		for f in d.get_files():
			d.remove(f)
		DirAccess.remove_absolute(_dir)
	_dir = ""


func _panel(director: AudioDirector) -> StartPanel:
	var panel := StartPanel.new(director)
	add_child_autofree(panel)
	return panel


func _main() -> Main:
	_dir = "user://test_sound_toggle_%d" % Time.get_ticks_usec()
	var main := Main.new()
	main.save_dir = _dir
	add_child_autofree(main)
	return main


func test_the_button_reads_on_for_an_unmuted_director() -> void:
	assert_eq(_panel(AudioDirector.new()).sound_button.text, "Sound: On")


func test_the_button_reads_off_for_a_muted_director() -> void:
	var director := AudioDirector.new()
	director.muted = true
	assert_eq(_panel(director).sound_button.text, "Sound: Off")


func test_pressing_the_button_mutes_and_pressing_again_unmutes() -> void:
	var director := AudioDirector.new()
	var panel: StartPanel = _panel(director)
	panel.sound_button.pressed.emit()
	assert_true(director.muted)
	assert_eq(panel.sound_button.text, "Sound: Off")
	panel.sound_button.pressed.emit()
	assert_false(director.muted)
	assert_eq(panel.sound_button.text, "Sound: On")


func test_the_button_is_a_touch_target() -> void:
	var button: Button = _panel(AudioDirector.new()).sound_button
	assert_gte(button.custom_minimum_size.y, 48.0)
	assert_gte(button.custom_minimum_size.x, 48.0)


func test_the_panel_fits_a_1280_by_720_window() -> void:
	var panel: StartPanel = _panel(AudioDirector.new())
	panel.show_error("No map for seed 999999. Try another seed.")
	await get_tree().process_frame
	var box: Control = panel.sound_button.get_parent()
	var needed: Vector2 = box.get_combined_minimum_size()
	assert_lte(needed.x, 1280.0)
	assert_lte(needed.y, 720.0)


func test_mute_survives_a_voyage_and_the_return_to_a_new_start_panel() -> void:
	var main: Main = _main()
	var first_id: int = main.start_panel.get_instance_id()
	main.start_panel.sound_button.pressed.emit()
	main.start_voyage(3, 5, 14)
	await get_tree().process_frame
	main.voyage_scene.hud.new_voyage_button.pressed.emit()
	await get_tree().process_frame
	assert_ne(main.start_panel.get_instance_id(), first_id)
	assert_true(main.audio.muted)
	assert_eq(main.start_panel.sound_button.text, "Sound: Off")


func test_mute_survives_a_trip_to_the_harbour() -> void:
	var main: Main = _main()
	main.start_panel.sound_button.pressed.emit()
	main.show_harbour()
	main.show_start()
	assert_eq(main.start_panel.sound_button.text, "Sound: Off")


func test_main_hands_its_director_to_the_voyage() -> void:
	var main: Main = _main()
	main.start_voyage(3, 5, 14)
	var runner: VoyageRunner = main.voyage_scene.runner
	var attached: bool = false
	for connection: Dictionary in runner.selection.picked.get_connections():
		attached = attached or (connection["callable"] as Callable).get_object() == main.audio
	assert_true(attached)
