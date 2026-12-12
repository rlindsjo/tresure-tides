class_name FleetPlanner
extends RefCounted
## Fleet-level decisions for one captain (spec M3 T7b): who goes for which
## target, and when to buy another ship. Pure functions over plain data.

## Buy a ship only when buy_urge is above this. Start value (decisions.md).
const BUY_URGE_THRESHOLD: float = 0.25
## Gold-equivalent of buying another ship, before the expansion weight: more
## than its price, because the new ship earns for the rest of the voyage. It
## must beat banking a full hold. Start value, decisions.md (M3-T19).
const SHIP_VALUE: float = 20.0


## Greedy assignment by descending score over all (ship, option) pairs. A
## target (target_key) goes to one ship only; BANK and IDLE options have no key
## and may repeat. `options_by_ship` maps ship id -> Array[AiOption]; `reserved`
## holds target keys already spoken for. Returns ship id -> AiOption; a ship
## with no usable option is missing from the result.
static func assign(options_by_ship: Dictionary, reserved: Dictionary = {}) -> Dictionary:
	var pairs: Array[AiOption] = []
	for ship_id: int in options_by_ship:
		for option: AiOption in options_by_ship[ship_id]:
			pairs.append(option)
	# `better` orders by score, kind, target id, ship id: a total order, so the
	# result does not depend on the dictionary's key order.
	pairs.sort_custom(func(a: AiOption, b: AiOption) -> bool: return AiOption.better(a, b))
	var taken: Dictionary = reserved.duplicate()
	var out: Dictionary = {}
	for option: AiOption in pairs:
		if out.has(option.ship_id):
			continue
		var key: String = option.target_key()
		if key != "" and taken.has(key):
			continue
		if key != "":
			taken[key] = true
		out[option.ship_id] = option
	return out


## expansion_weight * (1 - fleet_size / MAX_SHIPS) * time_left_fraction.
static func buy_urge(fleet_size: int, time_left_fraction: float, weights: Dictionary) -> float:
	return Personality.weight(weights, "expansion") \
			* (1.0 - float(fleet_size) / float(FleetRules.MAX_SHIPS)) * time_left_fraction


## Value of a BUY_SHIP option: SHIP_VALUE times the expansion weight.
static func ship_value(weights: Dictionary) -> float:
	return SHIP_VALUE * Personality.weight(weights, "expansion")


## True if the captain holds a harbour island (a place a ship can be bought).
static func holds_harbour(observation: Observation) -> bool:
	for claim: Dictionary in observation.claims:
		if claim["owner"] == observation.captain_id and claim.get("harbour", false):
			return true
	return false


## True while the captain saves gold for another ship (M3-T19): the fleet is
## below the limit, the buy urge is above BUY_URGE_THRESHOLD and it holds a
## harbour island other than home, where a ship can be bought.
static func wants_ship(observation: Observation, weights: Dictionary) -> bool:
	var fleet_size: int = observation.own_ships.size()
	if fleet_size >= FleetRules.MAX_SHIPS or observation.duration_ticks <= 0:
		return false
	var left: float = float(observation.duration_ticks - observation.tick) \
			/ float(observation.duration_ticks)
	if buy_urge(fleet_size, left, weights) <= BUY_URGE_THRESHOLD:
		return false
	return not buy_docks(observation).is_empty()


## The ship that keeps its purse while the captain saves for a ship: the one
## with the largest purse (lowest id on ties); -1 if no ship carries gold.
## The others bank their purses as usual, so gold is not idle on many ships.
static func saver(observation: Observation) -> int:
	var best_id: int = -1
	var best_purse: int = 0
	for view: Dictionary in observation.own_ships:
		var purse: int = view["purse"]
		if purse > best_purse or (purse == best_purse and purse > 0 and view["id"] < best_id):
			best_id = view["id"]
			best_purse = purse
	return best_id


## {island_id, dock} of every held harbour island other than home, in claim order.
static func buy_docks(observation: Observation) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for claim: Dictionary in observation.claims:
		if claim["owner"] == observation.captain_id and claim.get("harbour", false) \
				and claim["dock"] != observation.home_dock:
			out.append({"island_id": claim["island_id"], "dock": claim["dock"]})
	return out


## The id of the first ship (id order) that should buy now, or -1. It must not
## be drenched, be stopped on the dock of a held harbour island (never the home
## dock) and carry the price; the fleet must be below the limit with enough urge.
static func buyer(observation: Observation, weights: Dictionary) -> int:
	if not wants_ship(observation, weights):
		return -1
	var docks: Array[Vector2i] = []
	for entry: Dictionary in buy_docks(observation):
		docks.append(entry["dock"])
	for view: Dictionary in observation.own_ships:
		if view["drenched"] or not view["stopped"] or view["purse"] < FleetRules.SHIP_PRICE:
			continue
		if docks.has(view["cell"]):
			return view["id"]
	return -1
