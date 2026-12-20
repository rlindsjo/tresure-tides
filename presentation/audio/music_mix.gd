class_name MusicMix
extends RefCounted
## Pure volume maths for the background music: base level, fade-in at the
## start, and a temporary duck (e.g. under the victory jingle). No nodes.

const BASE_DB: float = -16.0
const FADE_IN_SECONDS: float = 2.0
const SILENT_DB: float = -80.0
const DUCK_DB: float = -8.0
const DUCK_DOWN_SECONDS: float = 0.2
const DUCK_HOLD_SECONDS: float = 2.3
const DUCK_UP_SECONDS: float = 0.5

var _time: float = 0.0
var _duck_started: float = -1.0e9


## Advances the clock by `delta` seconds.
func advance(delta: float) -> void:
	_time += delta


## Starts (or restarts) a duck at the current time.
func duck() -> void:
	_duck_started = _time


## Bus volume in dB right now.
func volume_db() -> float:
	return BASE_DB + fade_in_db(_time) + duck_db(_time - _duck_started)


## Offset in dB of the fade-in at `t` seconds since start (linear gain ramp).
static func fade_in_db(t: float) -> float:
	var gain: float = clampf(t / FADE_IN_SECONDS, 0.0, 1.0)
	if gain <= 0.0:
		return SILENT_DB - BASE_DB
	return linear_to_db(gain)


## Offset in dB of a duck that started `since` seconds ago: 0 before it starts and
## after it ends, DUCK_DB while held, linear ramps in between.
static func duck_db(since: float) -> float:
	if since < 0.0:
		return 0.0
	if since < DUCK_DOWN_SECONDS:
		return DUCK_DB * since / DUCK_DOWN_SECONDS
	var held_until: float = DUCK_DOWN_SECONDS + DUCK_HOLD_SECONDS
	if since < held_until:
		return DUCK_DB
	var up: float = (since - held_until) / DUCK_UP_SECONDS
	return DUCK_DB * (1.0 - up) if up < 1.0 else 0.0
