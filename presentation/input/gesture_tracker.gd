class_name GestureTracker
extends RefCounted
## Turns raw pointer events (touch fingers or the mouse) into gestures.
## Pure: no nodes, no Input; times are passed in as milliseconds.
##
## - TAP: released within TAP_SLOP_PX of the press and before LONG_PRESS_MSEC.
## - LONG_PRESS: held LONG_PRESS_MSEC within the slop (fires once, from
##   update() or move()); the release is then not a tap.
## - DRAG: one pointer moved beyond the slop; `delta` is the movement since the
##   last drag gesture (the first one includes the slop distance).
## - ZOOM: two pointers (pinch) or the mouse wheel; `factor` > 1 zooms in,
##   `position` is the centre. A pinch never ends in a tap or a drag.
## Mouse: left button = pointer 0, right click = a long-press (cancel).

enum Kind { TAP, LONG_PRESS, DRAG, ZOOM }

const TAP_SLOP_PX: float = 12.0
const LONG_PRESS_MSEC: int = 500
## Zoom factor of one wheel notch.
const WHEEL_STEP: float = 1.1
## Touch indices start at 0, so the mouse gets its own id.
const MOUSE_POINTER: int = -1
## Scroll units of a trackpad pan gesture to screen pixels.
const PAN_GESTURE_PX: float = 20.0


class Gesture extends RefCounted:
	var kind: int
	var position: Vector2
	var delta: Vector2 = Vector2.ZERO
	var factor: float = 1.0

	func _init(new_kind: int, new_position: Vector2) -> void:
		kind = new_kind
		position = new_position


class Pointer extends RefCounted:
	var start: Vector2
	var current: Vector2
	var start_msec: int
	## No longer a tap candidate (dragged, long-pressed or part of a pinch).
	var dead: bool = false
	var dragging: bool = false
	var long_fired: bool = false

	func _init(pos: Vector2, msec: int) -> void:
		start = pos
		current = pos
		start_msec = msec


## pointer id -> Pointer, in press order.
var _pointers: Dictionary = {}
var _pinch_ids: Array[int] = []
var _pinch_distance: float = 0.0


func press(id: int, pos: Vector2, msec: int) -> Array[Gesture]:
	var out: Array[Gesture] = []
	if _pointers.has(id):
		return out
	_pointers[id] = Pointer.new(pos, msec)
	if id == MOUSE_POINTER:
		return out  # the mouse never takes part in a pinch; it is handled on its own
	var touches: int = _pointers.size() - (1 if _pointers.has(MOUSE_POINTER) else 0)
	if _pinch_ids.is_empty() and touches == 2:
		_start_pinch()
	elif touches > 2:
		(_pointers[id] as Pointer).dead = true  # a third finger does nothing
	return out


func move(id: int, pos: Vector2, msec: int) -> Array[Gesture]:
	var out: Array[Gesture] = []
	var p: Pointer = _pointers.get(id)
	if p == null:
		return out
	var previous: Vector2 = p.current
	p.current = pos
	if _pinch_ids.has(id):
		_update_pinch(out)
		return out
	if p.dead and not p.dragging:
		return out
	if p.dragging:
		_add_drag(out, p, pos - previous)
		return out
	if pos.distance_to(p.start) > TAP_SLOP_PX:
		p.dragging = true
		p.dead = true
		_add_drag(out, p, pos - p.start)
		return out
	_check_long_press(p, msec, out)
	return out


func release(id: int, pos: Vector2, msec: int) -> Array[Gesture]:
	var out: Array[Gesture] = []
	var p: Pointer = _pointers.get(id)
	if p == null:
		return out
	p.current = pos
	if not p.dead and not p.long_fired:
		if pos.distance_to(p.start) <= TAP_SLOP_PX:
			if msec - p.start_msec >= LONG_PRESS_MSEC:
				out.append(Gesture.new(Kind.LONG_PRESS, p.start))
			else:
				out.append(Gesture.new(Kind.TAP, pos))
	_remove(id)
	return out


## The touch was cancelled by the system: forget it, no gesture.
func cancel(id: int) -> void:
	_remove(id)


func _remove(id: int) -> void:
	_pointers.erase(id)
	if _pinch_ids.has(id):
		_pinch_ids.clear()
		# The finger left behind must not turn into a tap, long-press or drag.
		for other: Pointer in _pointers.values():
			other.dead = true
			other.dragging = false


## Call every frame so a long-press fires while the finger is held still.
func update(msec: int) -> Array[Gesture]:
	var out: Array[Gesture] = []
	for p: Pointer in _pointers.values():
		_check_long_press(p, msec, out)
	return out


## Mouse button event. `button` is a MouseButton constant.
func mouse_button(button: int, pressed: bool, pos: Vector2, msec: int) -> Array[Gesture]:
	var out: Array[Gesture] = []
	match button:
		MOUSE_BUTTON_LEFT:
			if pressed:
				return press(MOUSE_POINTER, pos, msec)
			return release(MOUSE_POINTER, pos, msec)
		MOUSE_BUTTON_RIGHT:
			if pressed:
				out.append(Gesture.new(Kind.LONG_PRESS, pos))
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if pressed:
				var g := Gesture.new(Kind.ZOOM, pos)
				g.factor = WHEEL_STEP if button == MOUSE_BUTTON_WHEEL_UP else 1.0 / WHEEL_STEP
				out.append(g)
	return out


## Trackpad pinch (macOS): zoom about `pos`.
func magnify(factor: float, pos: Vector2) -> Array[Gesture]:
	var out: Array[Gesture] = []
	if factor > 0.0 and not is_equal_approx(factor, 1.0):
		var g := Gesture.new(Kind.ZOOM, pos)
		g.factor = factor
		out.append(g)
	return out


## Trackpad two-finger scroll: a DRAG whose delta moves the view like a swipe.
func pan(scroll_delta: Vector2, pos: Vector2) -> Array[Gesture]:
	var out: Array[Gesture] = []
	if scroll_delta != Vector2.ZERO:
		var g := Gesture.new(Kind.DRAG, pos)
		g.delta = -scroll_delta * PAN_GESTURE_PX
		out.append(g)
	return out


func mouse_motion(pos: Vector2, msec: int) -> Array[Gesture]:
	return move(MOUSE_POINTER, pos, msec)


func is_pinching() -> bool:
	return not _pinch_ids.is_empty()


func _check_long_press(p: Pointer, msec: int, out: Array[Gesture]) -> void:
	if p.dead or p.long_fired or p.dragging:
		return
	if msec - p.start_msec >= LONG_PRESS_MSEC \
			and p.current.distance_to(p.start) <= TAP_SLOP_PX:
		p.long_fired = true
		out.append(Gesture.new(Kind.LONG_PRESS, p.start))


func _add_drag(out: Array[Gesture], p: Pointer, delta: Vector2) -> void:
	var g := Gesture.new(Kind.DRAG, p.current)
	g.delta = delta
	out.append(g)


func _start_pinch() -> void:
	_pinch_ids.clear()
	for id: int in _pointers:
		if id == MOUSE_POINTER:
			continue
		_pinch_ids.append(id)
		(_pointers[id] as Pointer).dead = true
	_pinch_distance = _pinch_span()


func _pinch_span() -> float:
	var a: Pointer = _pointers[_pinch_ids[0]]
	var b: Pointer = _pointers[_pinch_ids[1]]
	return a.current.distance_to(b.current)


func _update_pinch(out: Array[Gesture]) -> void:
	var a: Pointer = _pointers[_pinch_ids[0]]
	var b: Pointer = _pointers[_pinch_ids[1]]
	var span: float = a.current.distance_to(b.current)
	if _pinch_distance <= 0.0 or span <= 0.0:
		_pinch_distance = span
		return
	var g := Gesture.new(Kind.ZOOM, (a.current + b.current) * 0.5)
	g.factor = span / _pinch_distance
	_pinch_distance = span
	if not is_equal_approx(g.factor, 1.0):
		out.append(g)
