class_name SimConstants
extends RefCounted
## Fixed simulation constants shared by every system.

const TICKS_PER_SECOND: int = 20
const BEACH_CRATE_FETCH_TICKS: int = 40  # 2.0 s
const DIG_BASE_TICKS: int = 60  # 3.0 s
const WALK_TICKS_PER_TILE: int = 10  # 0.5 s per land tile, charged each way


## Dig time in ticks for a treasure `walk_tiles` land tiles from its beach
## (round trip: the crew walks there and back).
static func dig_ticks(walk_tiles: int) -> int:
	return DIG_BASE_TICKS + 2 * walk_tiles * WALK_TICKS_PER_TILE


## Converts a duration in seconds to whole ticks (rounded to nearest).
static func seconds_to_ticks(seconds: float) -> int:
	return int(round(seconds * TICKS_PER_SECOND))
