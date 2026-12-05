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
	_handle(_tracker.update(Time.get_ticks_msec()))


func _unhandled_input(event: InputEvent) -> void:
	var msec: int = Time.get_ticks_msec()
	# Touches also arrive as emulated mouse events; use the touch ones only.
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_handle(_tracker.press(t.index, t.position, msec))
		else:
			_handle(_tracker.release(t.index, t.position, msec))
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_handle(_tracker.move(d.index, d.position, msec))
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var b := event as InputEventMouseButton
		_handle(_tracker.mouse_button(b.button_index, b.pressed, b.position, msec))
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		_handle(_tracker.mouse_motion((event as InputEventMouseMotion).position, msec))


func _handle(gestures: Array[GestureTracker.Gesture]) -> void:
	for g: GestureTracker.Gesture in gestures:
		match g.kind:
			GestureTracker.Kind.TAP:
				_order_at(g.position)
			GestureTracker.Kind.LONG_PRESS:
				runner.submit_player(CancelCommand.new())
			GestureTracker.Kind.DRAG:
				camera.pan_by_screen(g.delta)
			GestureTracker.Kind.ZOOM:
				camera.zoom_about(g.factor, g.position)


func _order_at(screen: Vector2) -> void:
	var state: VoyageState = runner.voyage.get_state()
	if state.ended:
		return
	var cmd: Command = OrderPicker.pick(state, runner.player_captain_id,
			camera.screen_to_cell(screen))
	if cmd == null:
		return
	if runner.submit_player(cmd):
		camera.recentre()
