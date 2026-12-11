class_name BuildingData
extends RefCounted
## Const table of harbour buildings (docs/specs/m5.md "Building data") and plot
## constants. Costs are per target level, paid when the work starts.

const RESOURCE_MAX: int = 999999

## Plots 0..8; 0..6 take buildings, 7 and 8 take statues/decorations.
const PLOT_COUNT: int = 9
const FIRST_DECOR_PLOT: int = 7

const DOCK: String = "dock"
const SHIPYARD: String = "shipyard"
const LUMBER_CAMP: String = "lumber_camp"
const FISHERY: String = "fishery"
const LIGHTHOUSE: String = "lighthouse"
const MAP_MAKER: String = "map_maker"
const TAVERN: String = "tavern"

## Building ids in sorted order (the tie-break order for builds finishing together).
const IDS: Array[String] = [DOCK, FISHERY, LIGHTHOUSE, LUMBER_CAMP, MAP_MAKER, SHIPYARD, TAVERN]

## Producers keep `since` and `stored` in their building record.
const PRODUCERS: Array[String] = [LUMBER_CAMP, FISHERY]

## Seconds per produced unit at levels 1..3 (index = level - 1).
const SECONDS_PER_UNIT: Dictionary = {
	LUMBER_CAMP: [150, 100, 70],
	FISHERY: [180, 120, 85],
}

## Stock resource each producer fills ("wood" or "fish").
const PRODUCES: Dictionary = {LUMBER_CAMP: "wood", FISHERY: "fish"}

## Storage holds at most this many seconds of production (8 hours).
const PRODUCTION_CAP_SECONDS: int = 8 * 3600

## Per building: one entry per target level (index = level - 1),
## each [gold, wood, fish, build seconds]. Dock level 1 is the new-game start
## building; its entry is free and instant (only reachable if the Dock is missing).
const LEVELS: Dictionary = {
	DOCK: [[0, 0, 0, 0], [20, 8, 0, 60], [40, 20, 4, 180]],
	SHIPYARD: [[15, 12, 0, 30], [35, 25, 0, 120], [55, 40, 0, 300]],
	LUMBER_CAMP: [[10, 0, 0, 0], [18, 12, 0, 120], [33, 25, 0, 240]],
	FISHERY: [[10, 4, 0, 0], [18, 12, 0, 120], [33, 25, 0, 240]],
	LIGHTHOUSE: [[17, 12, 0, 60], [39, 25, 4, 180]],
	MAP_MAKER: [[21, 15, 4, 90], [42, 28, 8, 240]],
	TAVERN: [[17, 12, 4, 60], [33, 20, 8, 180], [54, 32, 16, 300]],
}


static func exists(id: String) -> bool:
	return LEVELS.has(id)


static func is_producer(id: String) -> bool:
	return PRODUCERS.has(id)


## Seconds per unit of a producer at `level` (1..max_level).
static func seconds_per_unit(id: String, level: int) -> int:
	return int(SECONDS_PER_UNIT[id][level - 1])


## Most units a producer stores at `level` (8 hours of its rate).
static func storage_cap(id: String, level: int) -> int:
	return PRODUCTION_CAP_SECONDS / seconds_per_unit(id, level)


static func max_level(id: String) -> int:
	return (LEVELS[id] as Array).size()


## [gold, wood, fish] to reach `level` (1..max_level).
static func cost(id: String, level: int) -> Array[int]:
	var e: Array = LEVELS[id][level - 1]
	return [int(e[0]), int(e[1]), int(e[2])]


## Seconds of work to reach `level` (1..max_level).
static func build_seconds(id: String, level: int) -> int:
	return int(LEVELS[id][level - 1][3])


static func is_plot(plot: int) -> bool:
	return plot >= 0 and plot < PLOT_COUNT


static func is_building_plot(plot: int) -> bool:
	return plot >= 0 and plot < FIRST_DECOR_PLOT


## Plots 7 and 8 (statues).
static func is_decor_plot(plot: int) -> bool:
	return plot >= FIRST_DECOR_PLOT and plot < PLOT_COUNT
