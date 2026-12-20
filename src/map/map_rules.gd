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
## Fish patch points at sea.
const FISH_POINTS_MIN: int = 6
const FISH_POINTS_MAX: int = 10
## Wood crates on beaches.
const BEACH_CRATES_MIN: int = 8
const BEACH_CRATES_MAX: int = 12
## Longest land walk (4-neighbour steps) from a treasure's landing beach to its tile.
const TREASURE_MAX_WALK: int = 8

## Fairness: each home dock's mean distance to its nearest N loot sites.
const FAIRNESS_NEAREST_SITES: int = 6
## Largest mean may be at most this times the smallest mean.
const FAIRNESS_MAX_RATIO: float = 1.15
## Slack for floating point when comparing the ratio.
const FAIRNESS_EPSILON: float = 1e-9

## Wreck and treasure landing cells keep at least this Chebyshev distance from
## every home dock and harbour island dock (2 = never adjacent). Beach-crate
## landings and fish points keep it from home docks.
const LOOT_DOCK_MIN_CHEBYSHEV: int = 2

## Shore rules (M2d). Longest boat trip (steps over sea from the stop cell to
## the shore cell beside the beach tile) a loot site may need.
const MAX_BOAT_TILES: int = 4
## Longest land walk (4-neighbour steps) from a beach tile to a wood crate.
const CRATE_MAX_WALK: int = 3
## A dock moves at most this many tiles (Chebyshev) from its first choice, over
## a straight pier of at most this many tiles.
const DOCK_MAX_SHIFT: int = 3
## Water tiles kept between islands, so the shore buffer does not close gaps.
const ISLAND_GAP: int = 3

## M2e. A work order is a direct route (nearest stop by straight line) when the
## ship is at most this many tiles from a tile centre of the site's island
## (exactly this far counts); otherwise the ship sails to the reference stop.
const DIRECT_CONTACT_TILES: float = 8.0
