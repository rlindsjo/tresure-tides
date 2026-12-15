class_name AmbienceClock
extends RefCounted
## A 20 Hz presentation tick counted from frame deltas, for ambience on screens
## that have no simulation tick. Counts whole microseconds, so it does not drift.

const TICK_US: int = 1_000_000 / SimConstants.TICKS_PER_SECOND

var tick: int = 0
var _rest_us: int = 0


func advance(delta: float) -> void:
	_rest_us += maxi(0, int(round(delta * 1_000_000.0)))
	@warning_ignore("integer_division")
	tick += _rest_us / TICK_US
	_rest_us %= TICK_US


## How far we are into the next tick, in [0, 1).
func alpha() -> float:
	return float(_rest_us) / float(TICK_US)


func time() -> float:
	return AmbienceMotion.time_from_tick(tick, alpha())
