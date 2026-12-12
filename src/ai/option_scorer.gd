class_name OptionScorer
extends RefCounted
## Utility scoring for AI options. Every term is its own static function; the
## weights come only from Personality data. Numbers are an orchestrator choice
## (see docs/decisions.md).
##
## score = value_term - risk_term (+ bank_urgency_term for BANK)
## A forced bank scores FORCED_BANK_SCORE, above everything else.

## Value of one wood or fish item, a treasure chest, a map piece, in gold.
const ITEM_VALUE: float = 1.0
const TREASURE_VALUE: float = 5.0
const MAP_PIECE_VALUE: float = 3.0
## A bottle (M4-T7) reveals one treasure spot: a lead, worth less than the chest
## because a sail and a dig are still ahead. Start value, decisions.md (M4-T7).
const BOTTLE_VALUE: float = 3.0
## Extra value of owning one more island on top of its income (start value).
## Counted only while the fleet is under FleetRules.MAX_SHIPS and no harbour is held.
const EXPANSION_BONUS: float = 6.0
## Exploring is worth 1 gold-equivalent per this many new cells expected (T9).
const EXPLORE_CELLS_PER_GOLD: float = 10.0
## A tile of path costs this much of the "distance_k" weight in the divisor.
const DISTANCE_PER_TILE: float = 0.1
const BANK_URGENCY_SCALE: float = 2.0
## Rivals counted as a threat within this many tiles of the target.
const RISK_RADIUS_TILES: float = 8.0
## This many threatening rivals give risk 1.0.
const RISK_FULL_RIVALS: int = 3
## Spare seconds kept when deciding that a ship must head home.
const FORCED_BANK_MARGIN_S: float = 10.0
const FORCED_BANK_SCORE: float = 1000.0
## A ship heads home to bank (when not forced) only with at least this load in
## gold-equivalents (a full sloop hold). Start value, decisions.md (M3-T19).
const BANK_MIN_LOAD: float = 3.0
## ... or when the time left is below this many trips home. Start value,
## decisions.md (M3-T19).
const BANK_TIME_SHORT_FACTOR: float = 3.0
## An island pays this many gold every this many seconds (IncomeSystem).
const INCOME_GOLD: float = float(IncomeSystem.GOLD_PER_PERIOD)
const INCOME_PERIOD_S: float = float(IncomeSystem.PERIOD_TICKS) / float(SimConstants.TICKS_PER_SECOND)
const CLAIM_WORK_S: float = float(ClaimSystem.CLAIM_TICKS) / float(SimConstants.TICKS_PER_SECOND)


## Seconds a ship works at a target before it can sail home (rowing included, M2d).
## Wood crates on a beach take a fetch; fish is taken by sailing over it.
static func crate_work_s(kind: String, walk_tiles: int = 0, boat_tiles: int = 0) -> float:
	if kind != "wood":
		return 0.0
	return float(SimConstants.fetch_ticks(walk_tiles, boat_tiles)) \
		/ float(SimConstants.TICKS_PER_SECOND)


static func salvage_work_s(boat_tiles: int) -> float:
	return float(SimConstants.salvage_ticks(boat_tiles)) / float(SimConstants.TICKS_PER_SECOND)


static func dig_work_s(walk_tiles: int, boat_tiles: int = 0) -> float:
	return float(SimConstants.dig_ticks(walk_tiles, boat_tiles)) \
		/ float(SimConstants.TICKS_PER_SECOND)


## Value divided by distance: value * weight_value / (1 + tiles * k * weight_distance_k).
static func value_term(value: float, distance: float, weights: Dictionary) -> float:
	var divisor: float = 1.0 + distance * DISTANCE_PER_TILE \
			* Personality.weight(weights, "distance_k")
	return value * Personality.weight(weights, "value") / divisor


## What nearby rivals cost: risk (0..1) times what the ship carries times the risk weight.
static func risk_term(risk: float, carried_value: float, weights: Dictionary) -> float:
	return risk * carried_value * Personality.weight(weights, "risk")


## Extra push to bank: grows with cargo fill (0..1) and with the share of the voyage used.
static func bank_urgency_term(cargo_fill: float, time_left_s: float, total_s: float,
		weights: Dictionary) -> float:
	var used: float = 0.0 if total_s <= 0.0 else clampf(1.0 - time_left_s / total_s, 0.0, 1.0)
	return Personality.weight(weights, "bank_urgency") * BANK_URGENCY_SCALE \
			* (clampf(cargo_fill, 0.0, 1.0) + used) / 2.0


## True if sailing `path_tiles` home at `speed` plus the margin exceeds the time left.
static func forced_bank(path_tiles: float, speed: float, time_left_s: float) -> bool:
	return path_tiles / maxf(speed, 0.01) + FORCED_BANK_MARGIN_S > time_left_s


## True if a non-forced BANK may be offered (M3-T19): the ship carries at
## least bank_min_load(weights), or time is short (bank_time_short). AICaptain
## also offers it on the home dock and when the ship has nothing else to do.
static func bank_allowed(carried_load: float, home_steps: int, speed: float, time_left_s: float,
		weights: Dictionary = {}) -> bool:
	return carried_load >= bank_min_load(weights) \
			or bank_time_short(home_steps, speed, time_left_s)


## The personality's "bank_min_load" rule, or BANK_MIN_LOAD.
static func bank_min_load(weights: Dictionary) -> float:
	return float(Personality.rule(weights, "bank_min_load", BANK_MIN_LOAD))


## True when the time left is below BANK_TIME_SHORT_FACTOR trips home.
static func bank_time_short(home_steps: int, speed: float, time_left_s: float) -> bool:
	return float(home_steps) / maxf(speed, 0.01) * BANK_TIME_SHORT_FACTOR > time_left_s


## Risk 0..1 from the number of rivals near the target.
static func risk_from_rivals(rivals_near: int) -> float:
	return clampf(float(rivals_near) / float(RISK_FULL_RIVALS), 0.0, 1.0)


## Gold-equivalent of a wreck: gold, the items a ship with `free_slots` can take, a map piece.
static func wreck_value(gold: int, item_count: int, free_slots: int, map_piece: bool) -> float:
	return float(gold) + float(mini(item_count, free_slots)) * ITEM_VALUE \
			+ (MAP_PIECE_VALUE if map_piece else 0.0)


## Expected income of an island claimed after `travel_s` seconds, plus the expansion
## bonus when `with_bonus` (fleet not full and no harbour island held).
static func claim_value(time_left_s: float, travel_s: float, weights: Dictionary,
		with_bonus: bool = true) -> float:
	var held_s: float = maxf(0.0, time_left_s - travel_s - CLAIM_WORK_S)
	var income: float = floorf(held_s / INCOME_PERIOD_S) * INCOME_GOLD
	var bonus: float = 0.0
	if with_bonus:
		bonus = EXPANSION_BONUS * Personality.weight(weights, "expansion")
	return income * Personality.weight(weights, "claim") + bonus


## The score of an option. `inputs` keys: kind, value, distance, risk,
## carried_value, cargo_fill, time_left_s, total_s, forced. `value` of claims
## already holds the claim and expansion weights.
static func score(inputs: Dictionary, weights: Dictionary) -> float:
	if inputs.get("forced", false):
		return FORCED_BANK_SCORE
	var s: float = value_term(inputs["value"], inputs["distance"], weights) \
			- risk_term(inputs["risk"], inputs["carried_value"], weights)
	if inputs["kind"] == AiOption.Kind.BANK:
		s += bank_urgency_term(inputs["cargo_fill"], inputs["time_left_s"],
				inputs["total_s"], weights)
	return s
