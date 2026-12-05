class_name MapRules
extends RefCounted
## The numeric rules a valid SeaMap obeys. Shared by MapValidator and the
## map generator so both always agree.

const ISLANDS_MIN: int = 10
const ISLANDS_MAX: int = 16
const HARBOUR_ISLANDS_MIN: int = 5
const HARBOUR_ISLANDS_MAX: int = 8
const WRECKS_MIN: int = 6
const WRECKS_MAX: int = 10
## Treasure spots = wrecks carrying a map piece + this many extra.
const TREASURE_EXTRA_MIN: int = 1
const TREASURE_EXTRA_MAX: int = 2
const CRATE_POINTS_MIN: int = 12
const CRATE_POINTS_MAX: int = 20

## Fairness: each home dock's mean distance to its nearest N loot sites.
const FAIRNESS_NEAREST_SITES: int = 6
## Largest mean may be at most this times the smallest mean.
const FAIRNESS_MAX_RATIO: float = 1.15
## Slack for floating point when comparing the ratio.
const FAIRNESS_EPSILON: float = 1e-9

## Wrecks and treasure access tiles keep at least this Chebyshev distance from
## every home dock and harbour island dock (2 = never adjacent).
const LOOT_DOCK_MIN_CHEBYSHEV: int = 2
