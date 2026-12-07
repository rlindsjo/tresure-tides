class_name SimConstants
extends RefCounted
## Fixed simulation constants shared by every system.

const TICKS_PER_SECOND: int = 20
const BEACH_CRATE_FETCH_TICKS: int = 40  # 2.0 s
const DIG_BASE_TICKS: int = 60  # 3.0 s
const WALK_TICKS_PER_TILE: int = 10  # 0.5 s per land tile, charged each way

## Paint (spec M3 T2). Coverage is in points, 0..PAINT_MAX, in multiples of 5.
const PAINT_PER_HIT: int = 25
const PAINT_MAX: int = 100  # reaching it drenches the ship
const PAINT_SPEED_STEP: int = 25  # each whole step slows the ship by 10%
const SCRUB_POINTS: int = 5  # at sea: 25 points per 20 s
const SCRUB_TICKS: int = 80
const CLEAN_POINTS: int = 5  # at the home dock: 100 points in 60 ticks
const CLEAN_TICKS: int = 3
const DRENCH_TICKS: int = 60  # 3 s with the sails down
const DRENCH_COVERAGE_AFTER: int = 75


## Dig time in ticks for a treasure `walk_tiles` land tiles from its beach
## (round trip: the crew walks there and back).
static func dig_ticks(walk_tiles: int) -> int:
	return DIG_BASE_TICKS + 2 * walk_tiles * WALK_TICKS_PER_TILE


## Converts a duration in seconds to whole ticks (rounded to nearest).
static func seconds_to_ticks(seconds: float) -> int:
	return int(round(seconds * TICKS_PER_SECOND))
