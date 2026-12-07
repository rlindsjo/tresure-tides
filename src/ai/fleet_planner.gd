class_name FleetPlanner
extends RefCounted
## Fleet-level decisions for one captain (spec M3 T7b): who goes for which
## target, and when to buy another ship. Pure functions over plain data.

## Buy a ship only when buy_urge is above this. Start value (decisions.md).
const BUY_URGE_THRESHOLD: float = 0.25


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


## True if the captain holds a harbour island (a place a ship can be bought).
static func holds_harbour(observation: Observation) -> bool:
	for claim: Dictionary in observation.claims:
		if claim["owner"] == observation.captain_id and claim.get("harbour", false):
			return true
	return false


## The id of the first ship (id order) that should buy now, or -1. It must not
## be drenched, be stopped on the dock of a held harbour island (never the home
## dock) and carry the price; the fleet must be below the limit with enough urge.
static func buyer(observation: Observation, weights: Dictionary) -> int:
	var fleet_size: int = observation.own_ships.size()
	if fleet_size >= FleetRules.MAX_SHIPS or observation.duration_ticks <= 0:
		return -1
	var left: float = float(observation.duration_ticks - observation.tick) \
			/ float(observation.duration_ticks)
	if buy_urge(fleet_size, left, weights) <= BUY_URGE_THRESHOLD:
		return -1
	var docks: Array[Vector2i] = []
	for claim: Dictionary in observation.claims:
		if claim["owner"] == observation.captain_id and claim.get("harbour", false) \
				and claim["dock"] != observation.home_dock:
			docks.append(claim["dock"])
	for view: Dictionary in observation.own_ships:
		if view["drenched"] or not view["stopped"] or view["purse"] < FleetRules.SHIP_PRICE:
			continue
		if docks.has(view["cell"]):
			return view["id"]
	return -1
