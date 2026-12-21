extends GutTest
## Which player actions and sim ticks of a real voyage scene ask for cues.


class RecordingPlayer extends AudioCuePlayer:
	var played: Array[String] = []

	func play(cue: String) -> void:
		played.append(cue)


class ScriptedSource extends CommandSource:
	func accepts_player_commands() -> bool:
		return false


var _player: RecordingPlayer
var _director: AudioDirector
var _scene: VoyageScene


func _build(source: CommandSource = null) -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(40, 30),
		[Vector2i(20, 15)] as Array[Vector2i], [ShipClass.Kind.SLOOP] as Array[int])
	SimHelpers.put(v, v.get_state().captain_for_slot(0).id, Vector2i(20, 15))
	_player = RecordingPlayer.new()
	_director = AudioDirector.new(_player)
	# The rare "arrr" is random; keep these tests deterministic by switching it off.
	_director.rare_order = RareCue.new(RandomNumberGenerator.new(), 0.0, 20.0)
	_scene = VoyageScene.new()
	add_child_autofree(_scene)
	_scene.setup(v, source, null, {}, _director)
	_scene.runner.paused = true


func _state() -> VoyageState:
	return _scene.runner.voyage.get_state()


func _second_ship() -> Ship:
	return SimHelpers.add_ship(_scene.runner.voyage, _scene.runner.player_captain_id,
		Vector2i(24, 15))


func _tap(pos: Vector2) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventScreenTouch.new()
		e.pressed = pressed
		e.position = pos
		_scene.view.input.handle_event(e, 0 if pressed else 100)


## Screen position of open sea a few tiles from the player's ship.
func _sea() -> Vector2:
	var ship: Ship = _scene.runner.selected_ship()
	return _scene.view.camera.world_to_screen(ship.position + Vector2(-5, 0))


func _bank_events() -> Array[GameEvent]:
	return [GameEvent.make(BankingSystem.EVENT_ITEM_BANKED, 1,
		{"captain_id": _scene.runner.player_captain_id,
			"ship_id": _scene.runner.selection.selected_id, "item": "gold", "amount": 1})]


func test_starting_a_voyage_plays_no_select_cue() -> void:
	_build()
	_scene.runner.step_once()
	assert_eq(_player.played.count(AudioCue.SHIP_SELECT), 0)


func test_automatic_reselection_plays_no_select_cue() -> void:
	_build()
	_scene.runner.selection.selected_id = 999_999
	_scene.runner.selection.validate(_state())
	assert_ne(_scene.runner.selection.selected_id, 999_999)
	assert_eq(_player.played.count(AudioCue.SHIP_SELECT), 0)


func test_a_map_tap_on_an_own_ship_plays_select_and_no_order() -> void:
	_build()
	var second: Ship = _second_ship()
	_tap(_scene.view.camera.world_to_screen(_scene.runner.smoothed_position(second.id)))
	assert_eq(_scene.runner.selection.selected_id, second.id)
	assert_eq(_player.played, [AudioCue.SHIP_SELECT] as Array[String])


func test_a_ship_strip_press_plays_select() -> void:
	_build()
	var second: Ship = _second_ship()
	_scene.hud.refresh()
	for node: Node in _scene.hud.strip_box.get_children():
		if int(node.get_meta("ship_id")) == second.id:
			(node as Button).pressed.emit()
			break
	assert_eq(_scene.runner.selection.selected_id, second.id)
	assert_eq(_player.played, [AudioCue.SHIP_SELECT] as Array[String])


func test_picking_a_ship_that_is_not_the_players_plays_nothing() -> void:
	_build()
	assert_false(_scene.runner.selection.pick(_state(), 999_999))
	assert_eq(_player.played, [] as Array[String])


func test_an_accepted_tap_order_plays_order_once() -> void:
	_build()
	_tap(_sea())
	assert_false(_state().pending.is_empty())
	assert_eq(_player.played, [AudioCue.SHIP_ORDER] as Array[String])


func test_a_rejected_tap_order_plays_nothing() -> void:
	_build(ScriptedSource.new())
	_tap(_sea())
	assert_eq(_player.played, [] as Array[String])


func test_a_tap_that_picks_no_order_plays_nothing() -> void:
	_build()
	_tap(Vector2(-500_000, -500_000))
	assert_eq(_player.played, [] as Array[String])


func test_cancelling_an_order_plays_nothing() -> void:
	_build()
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = true
	_scene.view.input.handle_event(e, 0)
	assert_false(_state().pending.is_empty(), "the cancel was accepted")
	assert_eq(_player.played, [] as Array[String])


func test_ticked_events_of_the_player_reach_the_audio_player() -> void:
	_build()
	_scene.runner.ticked.emit(_bank_events())
	assert_eq(_player.played, [AudioCue.BANK] as Array[String])


func test_ticked_events_are_silent_while_muted() -> void:
	_build()
	_director.muted = true
	_scene.runner.ticked.emit(_bank_events())
	assert_eq(_player.played, [] as Array[String])


func test_a_voyage_scene_without_a_director_still_runs() -> void:
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(40, 30),
		[Vector2i(20, 15)] as Array[Vector2i], [ShipClass.Kind.SLOOP] as Array[int])
	var scene := VoyageScene.new()
	add_child_autofree(scene)
	scene.setup(v)
	scene.runner.step_once()
	assert_eq(scene.runner.voyage.get_state().tick, 1)
