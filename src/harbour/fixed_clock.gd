class_name FixedClock
extends HarbourClock
## Settable clock for tests: returns `time` until changed.

var time: int = 0


func _init(start: int = 0) -> void:
	time = start


func now() -> int:
	return time


## Moves the clock by `seconds` (may be negative to simulate a clock going back).
func advance_by(seconds: int) -> void:
	time += seconds
