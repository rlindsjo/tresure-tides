class_name SimConstants
extends RefCounted
## Fixed simulation constants shared by every system.

const TICKS_PER_SECOND: int = 20

## Voyage mode durations in seconds.
const MODE_SPRINT_SECONDS: float = 300.0
const MODE_STANDARD_SECONDS: float = 600.0
const MODE_LONG_HAUL_SECONDS: float = 900.0

const BEACH_CRATE_FETCH_TICKS: int = 40  # 2.0 s
const DIG_BASE_TICKS: int = 60  # 3.0 s
const WALK_TICKS_PER_TILE: int = 20  # 1.0 s per land tile (1 tile/s), charged each way (M2e)
const ROW_TICKS_PER_TILE: int = 10  # 0.5 s per boat tile (2 tiles/s), charged each way (M2e)
const SALVAGE_WORK_TICKS: int = 60  # 3.0 s working a wreck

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

## Cannons and dropped crates (spec M3 T3). Distances are in tiles.
const CANNON_RANGE_TILES: float = 6.0
const BALL_SPEED_TILES_PER_S: float = 12.0
const HIT_RADIUS_TILES: float = 0.6
const HOME_ZONE_TILES: float = 6.0  # no shooting within this of any home dock
const DROPPED_CRATE_LIFETIME_TICKS: int = 600  # 30 s
const GRAB_RANGE_TILES: float = 0.7
const TARGET_LOST_TICKS: int = 100  # 5 s out of the captain's sight
const BALL_SPREAD_GALLEON: float = 0.3
const BALL_SPREAD_BRIGANTINE: float = 0.2
const MAX_AIM_OFFSET_TILES: float = 2.0

## Merchants and port safety (spec M3 T4, T5).
const MERCHANT_FIRST_SPAWN_TICKS: int = 200
const MERCHANT_SPAWN_TICKS: int = 400  # about 20 s
const MERCHANT_SPAWN_JITTER_TICKS: int = 100
const MERCHANT_MAX_ALIVE: int = 6
const MERCHANT_SPEED_TILES_PER_S: float = 2.5
const MERCHANT_FLEE_SPEED_TILES_PER_S: float = 3.0
const MERCHANT_TRADE_TICKS: int = 40  # 2 s docked
const MERCHANT_CARGO_MIN: int = 8
const MERCHANT_CARGO_MAX: int = 16
const MERCHANT_PASSER_PERCENT: int = 40  # chance a new merchant only passes through
const MERCHANT_BOUNTY_PERCENT: int = 50  # of starting cargo, paid to the drencher
const MERCHANT_MAX_HITS: int = 3
const MERCHANT_HIT_CARGO_DROP: int = 2
const PORT_SAFETY_START: int = 70
const PORT_SAFETY_MAX: int = 100
const PORT_SAFETY_REFUSE_BELOW: int = 30
const RAID_PENALTY_OWN: int = 25
const RAID_PENALTY_NEAR: int = 10
const RAID_NEAR_TILES: float = 8.0
const PORT_RECOVER_POINTS: int = 5
const PORT_RECOVER_TICKS: int = 200  # 10 s
## M4 bottles and catch-up (spec docs/specs/m4.md T3).
const EVENT_SALT: int = 0x45564E54
const BOTTLE_SALT: int = 0x424F5454
const BOTTLE_FIRST_TICK: int = 600  # no bottle before 30 s
const BOTTLE_INTERVAL_TICKS: int = 500  # about 25 s
const BOTTLE_CATCHUP_INTERVAL_TICKS: int = 300  # 15 s while someone trails
const BOTTLE_JITTER_TICKS: int = 60  # plus or minus
const BOTTLE_LIFETIME_TICKS: int = 1200  # 60 s
const BOTTLE_MAX_ALIVE: int = 3
const BOTTLE_DOCK_CLEAR_TILES: float = 6.0
## M4 events (spec docs/specs/m4.md T4).
const EVENT_MIN_FRACTION: float = 0.25
const EVENT_MAX_FRACTION: float = 0.60
const EVENT_NONE_WEIGHT: int = 1
const EVENT_KIND_WEIGHT: int = 2
const EVENT_DOCK_CLEAR_TILES: float = 8.0
const FOG_BANK_TICKS: int = 600  # 30 s
const FOG_BANK_RADIUS_TILES: float = 5.0
const FOG_BANK_VISION: float = 2.5
const REVEAL_EVENT_COUNT: int = 1
## Dug treasure comes back (BAL-4): base delay and jitter (plus or minus).
const TREASURE_SALT: int = 0x54524553
const TREASURE_RESPAWN_TICKS: int = 90 * TICKS_PER_SECOND
const TREASURE_RESPAWN_JITTER_TICKS: int = 15 * TICKS_PER_SECOND
## M4 tailwind lanes and sea serpent (spec docs/specs/m4.md T5).
const LANE_TICKS: int = 800  # 40 s
const LANE_COUNT: int = 2
const LANE_LENGTH_TILES: float = 12.0
const LANE_HALF_WIDTH_TILES: float = 1.5
const LANE_SPEED_FACTOR: float = 1.3
const LANE_ALIGN_COS: float = 0.5  # heading within 60 degrees of the lane
const LANE_MAX_TRIES: int = 10
const SERPENT_TICKS: int = 800  # 40 s
const SERPENT_SPEED_TILES_PER_S: float = 2.0
const SERPENT_SWALLOW_RADIUS_TILES: float = 1.0
const SERPENT_COOLDOWN_TICKS: int = 40  # 2 s between swallows
const SERPENT_WAYPOINT_TICKS: int = 80  # new waypoint every 4 s
const SERPENT_WAYPOINT_TILES: float = 6.0
const CATCHUP_MIN_GAP: int = 5
const CATCHUP_MIN_TILES: float = 3.0
const CATCHUP_MAX_TILES: float = 8.0


## Rowing time in ticks for a boat distance of `boat_tiles` (there and back).
static func row_ticks(boat_tiles: int) -> int:
	return 2 * boat_tiles * ROW_TICKS_PER_TILE


## Salvage time of a wreck on the beach tile: work plus rowing both ways.
static func salvage_ticks(boat_tiles: int) -> int:
	return SALVAGE_WORK_TICKS + row_ticks(boat_tiles)


## Wood fetch time: loading, the walk to the crate and back, rowing both ways.
static func fetch_ticks(walk_tiles: int, boat_tiles: int) -> int:
	return BEACH_CRATE_FETCH_TICKS + 2 * walk_tiles * WALK_TICKS_PER_TILE + row_ticks(boat_tiles)


## Dig time: digging, the walk to the X and back (`walk_tiles` from the
## beach), rowing both ways.
static func dig_ticks(walk_tiles: int, boat_tiles: int) -> int:
	return DIG_BASE_TICKS + 2 * walk_tiles * WALK_TICKS_PER_TILE + row_ticks(boat_tiles)


## Converts a duration in seconds to whole ticks (rounded to nearest).
static func seconds_to_ticks(seconds: float) -> int:
	return int(round(seconds * TICKS_PER_SECOND))
