class_name SimConstants
extends RefCounted
## Fixed simulation constants shared by every system.

const TICKS_PER_SECOND: int = 20


## Converts a duration in seconds to whole ticks (rounded to nearest).
static func seconds_to_ticks(seconds: float) -> int:
	return int(round(seconds * TICKS_PER_SECOND))
