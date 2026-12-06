class_name VoyageInput
extends Node
## Touch and mouse input for the voyage: tap = order, long-press or right click
## = cancel, drag = pan, pinch or wheel = zoom. Uses _unhandled_input so taps
## on HUD controls never reach the map.

var runner: VoyageRunner
var camera: VoyageCamera
var _tracker := GestureTracker.new()


func setup(new_runner: VoyageRunner, new_camera: VoyageCamera) -> void:
	runner = new_runner
	camera = new_camera


func _process(_delta: float) -> void:
	process_at(Time.get_ticks_msec())


func _unhandled_input(event: InputEvent) -> void:
	handle_event(event, Time.get_ticks_msec())


## Long-presses fire while the finger is held still.
func process_at(msec: int) -> void:
	_handle(_tracker.update(msec))


func handle_event(event: InputEvent, msec: int) -> void:
	# Touches also arrive as emulated mouse events and the other way round;
	# emulated events are ignored so nothing counts twice.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.canceled:
			_tracker.cancel(t.index)
		elif t.pressed:
			_handle(_tracker.press(t.index, t.position, msec))
		else:
			_handle(_tracker.release(t.index, t.position, msec))
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_handle(_tracker.move(d.index, d.position, msec))
	elif event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		_handle(_tracker.mouse_button(b.button_index, b.pressed, b.position, msec))
	elif event is InputEventMouseMotion:
		_handle(_tracker.mouse_motion((event as InputEventMouseMotion).position, msec))
	elif event is InputEventMagnifyGesture:
		var m := event as InputEventMagnifyGesture
		_handle(_tracker.magnify(m.factor, m.position))
	elif event is InputEventPanGesture:
		var g := event as InputEventPanGesture
		_handle(_tracker.pan(g.delta, g.position))


func _handle(gestures: Array[GestureTracker.Gesture]) -> void:
	for g: GestureTracker.Gesture in gestures:
		match g.kind:
			GestureTracker.Kind.TAP:
				_order_at(g.position)
			GestureTracker.Kind.LONG_PRESS:
				_cancel_first_ship()
			GestureTracker.Kind.DRAG:
				camera.pan_by_screen(g.delta)
			GestureTracker.Kind.ZOOM:
				camera.zoom_about(g.factor, g.position)


## Fleet selection comes in T3; until then orders go to the captain's first ship.
func _cancel_first_ship() -> void:
	var ship: Ship = runner.voyage.get_state().first_ship_of(runner.player_captain_id)
	if ship == null:
		return
	var cmd := CancelCommand.new()
	cmd.ship_id = ship.id
	runner.submit_player(cmd)


func _order_at(screen: Vector2) -> void:
	var state: VoyageState = runner.voyage.get_state()
	if state.ended:
		return
	var ship: Ship = state.first_ship_of(runner.player_captain_id)
	if ship == null:
		return
	var cmd: Command = OrderPicker.pick(state, runner.player_captain_id, ship.id,
			camera.screen_to_cell(screen))
	if cmd == null:
		return
	if runner.submit_player(cmd):
		camera.recentre()
