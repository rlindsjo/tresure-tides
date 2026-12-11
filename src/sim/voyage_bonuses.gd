class_name VoyageBonuses
extends RefCounted
## The harbour's effects on a voyage (spec M5 "Effects on a voyage") as a plain
## dictionary. They apply to the player's captain (slot 0) only; every other
## captain always gets `DEFAULTS`. The harbour builds the dictionary
## (HarbourEffects); the sim only reads it, so it never depends on `src/harbour`.
## All defaults give exactly the rules without a harbour.
##
## Scaling is integer: `ticks * percent / 100`, rounded down, at least 1 tick
## (a 0-tick action would finish on the tick it starts and a 0 reload would let a
## ship fire every tick; with the allowed percents, 1..100, the floor only matters
## for very short base times).

const VISION_BONUS: String = "vision_bonus"
const TRADE_FEE_PERCENT: String = "trade_fee_percent"
const CLEAN_TICKS: String = "clean_ticks"
const BUYABLE_CLASSES: String = "buyable_classes"
const START_MAP_PIECES: String = "start_map_pieces"
const RELOAD_PERCENT: String = "reload_percent"
const SALVAGE_PERCENT: String = "salvage_percent"
const CLAIM_PERCENT: String = "claim_percent"

const SLOOP: String = "sloop"
const BRIGANTINE: String = "brigantine"
const GALLEON: String = "galleon"
## Class names in ShipClass.Kind order (index = kind).
const CLASS_NAMES: Array[String] = [SLOOP, BRIGANTINE, GALLEON]

## Full home-dock clean (100 points) in ticks today: CLEAN_POINTS every CLEAN_TICKS.
const DEFAULT_CLEAN_TICKS: int = 100 / SimConstants.CLEAN_POINTS * SimConstants.CLEAN_TICKS

const DEFAULTS: Dictionary = {
	VISION_BONUS: 0,
	TRADE_FEE_PERCENT: 100,
	CLEAN_TICKS: DEFAULT_CLEAN_TICKS,
	BUYABLE_CLASSES: [SLOOP],
	START_MAP_PIECES: 0,
	RELOAD_PERCENT: 100,
	SALVAGE_PERCENT: 100,
	CLAIM_PERCENT: 100,
}

## Allowed values per int key: [min, max, step] (value - min must be a multiple of step).
## Trade fee steps of 25 map onto the merchants' dock levels 1..3; clean ticks steps
## of 20 keep a whole number of ticks per 5-point clean step (20 steps make 100).
const RANGES: Dictionary = {
	VISION_BONUS: [0, 2, 1],
	TRADE_FEE_PERCENT: [100, 150, 25],
	CLEAN_TICKS: [20, DEFAULT_CLEAN_TICKS, 20],
	START_MAP_PIECES: [0, 1, 1],
	RELOAD_PERCENT: [1, 100, 1],
	SALVAGE_PERCENT: [1, 100, 1],
	CLAIM_PERCENT: [1, 100, 1],
}


static func defaults() -> Dictionary:
	return DEFAULTS.duplicate(true)


## Empty if `d` has exactly the bonus keys with allowed values, else what is wrong.
## Numbers may be floats with whole values (JSON); see normalised.
static func error(d: Dictionary) -> String:
	for key: Variant in d:
		if not DEFAULTS.has(key):
			return "unknown bonus key %s" % str(key)
	for key: String in RANGES:
		var v: Variant = d.get(key, null)
		if not SimDict.is_num(v) or float(v) != floorf(float(v)):
			return "bonus %s is not a whole number" % key
		var r: Array = RANGES[key]
		var n: int = int(v)
		if n < int(r[0]) or n > int(r[1]) or (n - int(r[0])) % int(r[2]) != 0:
			return "bonus %s out of range: %d" % [key, n]
	var classes: Variant = d.get(BUYABLE_CLASSES, null)
	if not classes is Array:
		return "bonus buyable_classes is not an array"
	if not (classes as Array).has(SLOOP):
		return "bonus buyable_classes lacks sloop"
	var seen: Array[String] = []
	for c: Variant in classes:
		if not c is String or not CLASS_NAMES.has(c) or seen.has(c):
			return "bonus buyable_classes has a bad or repeated entry"
		seen.append(c)
	return ""


static func is_valid(d: Dictionary) -> bool:
	return error(d) == ""


## A valid copy with int values and classes in class order, or null if invalid.
## An empty dictionary means "no bonuses" and gives the defaults.
static func normalised(d: Dictionary) -> Variant:
	if d.is_empty():
		return defaults()
	if not is_valid(d):
		return null
	var out: Dictionary = {}
	for key: String in RANGES:
		out[key] = int(d[key])
	var classes: Array = []
	for name: String in CLASS_NAMES:
		if (d[BUYABLE_CLASSES] as Array).has(name):
			classes.append(name)
	out[BUYABLE_CLASSES] = classes
	return out


## True if the (valid) bonuses change nothing.
static func is_default(d: Dictionary) -> bool:
	return d.is_empty() or StateHash.of(d) == StateHash.of(DEFAULTS)


## `ticks * percent / 100`, rounded down, at least 1.
static func scale(ticks: int, percent: int) -> int:
	return maxi(1, ticks * percent / 100)


## True for the player's captain (slot 0), the only one bonuses apply to.
static func applies_to(state: VoyageState, captain_id: int) -> bool:
	var captain: Captain = state.get_captain(captain_id)
	return captain != null and captain.slot == 0


## The value of an int bonus for a captain: the voyage's for the player, the
## default for everybody else.
static func value(state: VoyageState, captain_id: int, key: String) -> int:
	if applies_to(state, captain_id):
		return int(state.bonuses.get(key, DEFAULTS[key]))
	return int(DEFAULTS[key])


## The captain's dock level 1..3 for merchant port choice: the trade fee 100/125/150
## percent maps to levels 1/2/3 (RANGES keeps the fee on those 25-point steps);
## 1 for every captain but the player.
static func dock_level(state: VoyageState, captain_id: int) -> int:
	var r: Array = RANGES[TRADE_FEE_PERCENT]
	return 1 + (value(state, captain_id, TRADE_FEE_PERCENT) - int(r[0])) / int(r[2])


## Ship class kinds the captain may buy (ShipClass.Kind values, ascending).
static func buyable_kinds(state: VoyageState, captain_id: int) -> Array[int]:
	var names: Array = DEFAULTS[BUYABLE_CLASSES]
	if applies_to(state, captain_id):
		names = state.bonuses.get(BUYABLE_CLASSES, names)
	var out: Array[int] = []
	for kind: int in CLASS_NAMES.size():
		if names.has(CLASS_NAMES[kind]):
			out.append(kind)
	return out


## The ShipClass.Kind for a class name, or -1.
static func kind_of(class_name_text: String) -> int:
	return CLASS_NAMES.find(class_name_text)


## Ticks per 5-point home-dock clean step for the captain (CLEAN_TICKS by default).
static func clean_step_ticks(state: VoyageState, captain_id: int) -> int:
	return maxi(1, value(state, captain_id, CLEAN_TICKS) * SimConstants.CLEAN_POINTS / 100)


## Vision apothem in tiles for the captain outside a fog bank.
static func vision_radius(state: VoyageState, captain_id: int) -> float:
	return FogSystem.VISION_RADIUS + float(value(state, captain_id, VISION_BONUS))
