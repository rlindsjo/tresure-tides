class_name HarbourClock
extends RefCounted
## Source of harbour time in whole Unix seconds. The real clock lives in
## presentation/ (the only place that reads system time); src/ only sees this
## interface. FixedClock is the test double.


## Current time in whole Unix seconds. Subclasses override.
func now() -> int:
	return 0
