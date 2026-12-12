class_name CombatOptions
extends RefCounted
## T8: the raid, chase, guard and grab options of one ship, as unscored
## AiOptions (value and path length set). AICaptain scores them with
## OptionScorer. Pure functions over an Observation; the AI only uses what it
## sees. Numbers are start values (decisions.md).

## The ship sails to within this many tiles of its target, then stops.
const CLOSE_IN_TILES: float = 4.5
## A TargetCommand is sent from this distance (cannon range plus a margin).
const TARGET_RANGE_TILES: float = SimConstants.CANNON_RANGE_TILES + 1.0
## Flat gold-equivalent of one own port's trade, used to price a raid's effect
## on port safety: care * (penalty / 100) * this per own port.
const PORT_TRADE_ESTIMATE: float = 4.0
## A rival with cargo this close to an own port, or a recent raid, calls for a guard.
const GUARD_RADIUS_TILES: float = 10.0
## Guard cell distance from the port (home ports: just outside the home zone,
## because nobody can shoot from inside it).
const GUARD_STANDOFF_TILES: float = 3.0
const GUARD_HOME_STANDOFF_TILES: float = SimConstants.HOME_ZONE_TILES + 1.0
## Guard value floor when safety is full and a rival is merely near.
const GUARD_MIN_VALUE: float = 1.0
## The guard spot snaps to the nearest open cell within this many tiles (shore buffer).
const GUARD_SNAP_RANGE: int = 3
const GRAB_VALUE: float = 1.0
## A merchant within this many tiles (straight line) of the ship is "near":
## a raid that pays (value after the port-safety cost above 0) is worth
## RAID_NEAR_FACTOR times as much, so a close merchant outscores loot. It never
## makes a raid that does not pay worth doing. Start values, decisions.md (M3-T19).
const RAID_NEAR_TILES: float = 10.0
const RAID_NEAR_FACTOR: float = 2.0
## A target (merchant or rival ship) is sent again when the aim lead moved more than this
## (tiles) since the last TargetCommand. Start value, decisions.md (M3-T19).
const LEAD_RESEND_TILES: float = 0.25
## Aim offsets stay just inside the sim's limit (TargetCommand validation).
const MAX_AIM_TILES: float = SimConstants.MAX_AIM_OFFSET_TILES - 0.01


static func candidates(view: Dictionary, obs: Observation, weights: Dictionary, path: AiPath,
		taken: Dictionary) -> Array[AiOption]:
	var out: Array[AiOption] = []
	_raids(view, obs, weights, path, taken, out)
	_chases(view, obs, weights, path, taken, out)
	_guards(view, obs, weights, path, taken, out)
	_grabs(view, obs, weights, path, taken, out)
	return out


## True if `position` is within HOME_ZONE_TILES of any home dock centre.
static func in_home_zone(obs: Observation, position: Vector2) -> bool:
	for dock: Vector2i in obs.home_docks:
		if (Vector2(dock) + Vector2(0.5, 0.5)).distance_to(position) \
				<= SimConstants.HOME_ZONE_TILES:
			return true
	return false


## Own other ships that are not drenched within the risk radius of `centre`.
static func friends_near(obs: Observation, ship_id: int, centre: Vector2) -> int:
	var n: int = 0
	for other: Dictionary in obs.own_ships:
		if other["id"] != ship_id and not other["drenched"] \
				and (other["position"] as Vector2).distance_to(centre) <= OptionScorer.RISK_RADIUS_TILES:
			n += 1
	return n


## What a raid costs in gold-equivalents through port safety: the own-port
## penalty on every own port, plus the near-raid penalty on own ports close to the merchant.
static func raid_safety_cost(obs: Observation, weights: Dictionary, merchant_position: Vector2) -> float:
	var care: float = Personality.weight(weights, "port_safety_care")
	var own: float = float(SimConstants.RAID_PENALTY_OWN) / float(SimConstants.PORT_SAFETY_MAX)
	var near: float = float(SimConstants.RAID_PENALTY_NEAR) / float(SimConstants.PORT_SAFETY_MAX)
	var cost: float = care * own * PORT_TRADE_ESTIMATE * float(obs.ports.size())
	for port: Dictionary in obs.ports:
		if (Vector2(port["cell"]) + Vector2(0.5, 0.5)).distance_to(merchant_position) \
				<= SimConstants.RAID_NEAR_TILES:
			cost += care * near * PORT_TRADE_ESTIMATE
	return cost


## True when the option has a target the ship may aim at now: the ship is not
## drenched, the target is outside every home zone and within TARGET_RANGE_TILES.
static func in_target_range(view: Dictionary, option: AiOption, obs: Observation) -> bool:
	if option.aim_kind == "" or view["drenched"] or in_home_zone(obs, option.aim_position):
		return false
	return (view["position"] as Vector2).distance_to(option.aim_position) <= TARGET_RANGE_TILES


## True if the ship's current target is the option's target.
static func aims_at(view: Dictionary, option: AiOption) -> bool:
	return view["target_kind"] == option.aim_kind and view["target_id"] == option.aim_id


## The drench bounty (gold, banked at once for the third hit) as a raid value:
## the full bounty scaled by how close the merchant is to drenching, so a merchant
## already hit twice is worth more than a fresh one. Traders and passers alike.
static func bounty_value(m: Dictionary) -> float:
	var bounty: float = float(int(m.get("starting_cargo", 0)) * SimConstants.MERCHANT_BOUNTY_PERCENT / 100)
	var progress: float = float(int(m.get("hits", 0)) + 1) / float(SimConstants.MERCHANT_MAX_HITS)
	return bounty * minf(progress, 1.0)


## Raid value from its value after the port-safety cost (M3-T19): 0 when that
## does not pay, times RAID_NEAR_FACTOR when the merchant is within
## RAID_NEAR_TILES of the ship.
static func raid_value(net: float, distance_tiles: float) -> float:
	if net <= 0.0:
		return 0.0
	return net * RAID_NEAR_FACTOR if distance_tiles <= RAID_NEAR_TILES else net


## Aim lead for a target moving at `velocity` (tiles per second) seen from
## `shooter`: where it will be when a ball fired now lands (M3-T19). Balls aim
## at the target's position at fire time, so a moving merchant is otherwise
## missed beyond a few tiles. Clamped to MAX_AIM_TILES.
static func lead_offset(shooter: Vector2, target: Vector2, velocity: Vector2) -> Vector2:
	var flight_s: float = shooter.distance_to(target) / SimConstants.BALL_SPEED_TILES_PER_S
	return (velocity * flight_s).limit_length(MAX_AIM_TILES)


## Raids need a free cargo slot (a full ship could not grab what it knocks
## off), unless the personality raids to hurt rival ports
## ("raid_rival_port_bonus" above 1).
static func _raids(view: Dictionary, obs: Observation, weights: Dictionary, path: AiPath,
		taken: Dictionary, out: Array[AiOption]) -> void:
	var spoiler: bool = float(Personality.rule(weights, "raid_rival_port_bonus", 1.0)) > 1.0
	if not spoiler and view["slots"] - (view["cargo"] as Array).size() <= 0:
		return
	for m: Dictionary in obs.merchants:
		var position: Vector2 = m["position"]
		if m["untouchable"] or m["cargo_count"] <= 0 or in_home_zone(obs, position) \
				or taken.has("merchant:" + str(m["id"])):
			continue
		var min_distance: float = float(Personality.rule(weights, "raid_min_port_distance", 0.0))
		if min_distance > 0.0 and _near_own_port(obs, position, min_distance):
			continue
		var gross: float = (float(m["cargo_count"]) + bounty_value(m)) \
				* Personality.weight(weights, "raid_merchant")
		if _near_rival_port(obs, position, Personality.RIVAL_PORT_TILES):
			gross *= float(Personality.rule(weights, "raid_rival_port_bonus", 1.0))
		var value: float = raid_value(gross - raid_safety_cost(obs, weights, position),
				(view["position"] as Vector2).distance_to(position))
		if value <= 0.0:
			continue
		_add(out, obs, AiOption.Kind.RAID_MERCHANT, view, path, position, m["id"], value,
				TargetCommand.KIND_MERCHANT)


## True if `position` is within `radius` tiles of any own port.
static func _near_own_port(obs: Observation, position: Vector2, radius: float) -> bool:
	for port: Dictionary in obs.ports:
		if (Vector2(port["cell"]) + Vector2(0.5, 0.5)).distance_to(position) <= radius:
			return true
	return false


## True if `position` is within `radius` tiles of a rival's home dock or of a
## dock of an island a rival holds (the only rival ports the AI can know).
static func _near_rival_port(obs: Observation, position: Vector2, radius: float) -> bool:
	var docks: Array[Vector2i] = []
	for dock: Vector2i in obs.home_docks:
		if dock != obs.home_dock:
			docks.append(dock)
	for claim: Dictionary in obs.claims:
		if claim["owner"] != -1 and claim["owner"] != obs.captain_id:
			docks.append(claim["dock"])
	for dock: Vector2i in docks:
		if (Vector2(dock) + Vector2(0.5, 0.5)).distance_to(position) <= radius:
			return true
	return false


static func _chases(view: Dictionary, obs: Observation, weights: Dictionary, path: AiPath,
		taken: Dictionary, out: Array[AiOption]) -> void:
	var richest: int = 0
	if bool(Personality.rule(weights, "chase_richest", false)):
		for r: Dictionary in obs.other_ships:
			if not r["drenched"] and not in_home_zone(obs, r["position"]) \
					and not taken.has("rival:" + str(r["id"])):
				richest = maxi(richest, r["cargo_count"])
	for r: Dictionary in obs.other_ships:
		var position: Vector2 = r["position"]
		if r["cargo_count"] <= 0 or r["drenched"] or in_home_zone(obs, position) \
				or taken.has("rival:" + str(r["id"])) or r["cargo_count"] < richest:
			continue
		_add(out, obs, AiOption.Kind.CHASE_RIVAL, view, path, position, r["id"],
				float(r["cargo_count"]) * Personality.weight(weights, "chase_rival"),
				TargetCommand.KIND_SHIP)


static func _guards(view: Dictionary, obs: Observation, weights: Dictionary, path: AiPath,
		taken: Dictionary, out: Array[AiOption]) -> void:
	for port: Dictionary in obs.ports:
		if taken.has("guard:" + port["key"]):
			continue
		var centre: Vector2 = Vector2(port["cell"]) + Vector2(0.5, 0.5)
		var rival: Dictionary = _nearest_rival(obs, centre)
		if rival.is_empty():
			continue
		var cargo_near: bool = false
		for r: Dictionary in obs.other_ships:
			if r["cargo_count"] > 0 and (r["position"] as Vector2).distance_to(centre) \
					<= GUARD_RADIUS_TILES:
				cargo_near = true
		if not port["recent_raid"] and not cargo_near:
			continue
		var standoff: float = GUARD_HOME_STANDOFF_TILES if port["is_home"] else GUARD_STANDOFF_TILES
		var toward: Vector2 = (rival["position"] as Vector2) - centre
		var direction: Vector2 = toward.normalized() if toward.length() > 0.001 else Vector2.RIGHT
		var cell: Vector2i = path.nearest_open(Vector2i((centre + direction * standoff).floor()),
				GUARD_SNAP_RANGE)
		if cell == Passability.NO_CELL:
			continue  # no open water within reach of the guard spot
		var steps: int = path.length(view["cell"], cell)
		var value: float = Personality.weight(weights, "guard_port") \
				* maxf(float(100 - port["safety"]) / 10.0, GUARD_MIN_VALUE)
		if steps < 0 or value <= 0.0:
			continue
		var option := AiOption.make(AiOption.Kind.GUARD_PORT, cell, rival["id"], view["id"])
		option.port_key = port["key"]
		option.value = value
		option.distance = steps
		option.aim_kind = TargetCommand.KIND_SHIP
		option.aim_id = rival["id"]
		option.aim_position = rival["position"]
		out.append(option)


## The closest visible rival within the guard radius of `centre` that can be
## shot (not drenched, outside every home zone); ties go to the lower id.
static func _nearest_rival(obs: Observation, centre: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_distance: float = INF
	for r: Dictionary in obs.other_ships:
		var position: Vector2 = r["position"]
		var d: float = position.distance_to(centre)
		if d > GUARD_RADIUS_TILES or r["drenched"] or in_home_zone(obs, position):
			continue
		if d < best_distance - 1e-6:
			best = r
			best_distance = d
	return best


static func _grabs(view: Dictionary, obs: Observation, weights: Dictionary, path: AiPath,
		taken: Dictionary, out: Array[AiOption]) -> void:
	if view["slots"] - (view["cargo"] as Array).size() <= 0:
		return
	var value: float = GRAB_VALUE * Personality.weight(weights, "grab_dropped")
	if value <= 0.0:
		return
	for drop: Dictionary in obs.dropped:
		if taken.has("dropped:" + str(drop["id"])):
			continue
		var cell := Vector2i((drop["position"] as Vector2).floor())
		var steps: int = path.length(view["cell"], cell)
		if steps < 0:
			continue
		var travel_ticks: float = float(steps) / maxf(view["speed"], 0.01) \
				* float(SimConstants.TICKS_PER_SECOND)
		if obs.tick + travel_ticks >= float(drop["expires_tick"]):
			continue
		var option := AiOption.make(AiOption.Kind.GRAB_DROPPED, cell, drop["id"], view["id"])
		option.value = value
		option.distance = steps
		out.append(option)


## Adds a raid or chase option: sail to the first route cell within CLOSE_IN_TILES
## whose centre is outside every home zone (nobody can shoot from inside one).
static func _add(out: Array[AiOption], obs: Observation, kind: int, view: Dictionary,
		path: AiPath, position: Vector2, target_id: int, value: float, aim_kind: String) -> void:
	var route: Array[Vector2i] = path.route(view["cell"], Vector2i(position.floor()))
	if route.is_empty():
		return
	var index: int = -1
	for i: int in route.size():
		var centre: Vector2 = Vector2(route[i]) + Vector2(0.5, 0.5)
		if centre.distance_to(position) <= CLOSE_IN_TILES and not in_home_zone(obs, centre):
			index = i
			break
	if index < 0:
		return
	var option := AiOption.make(kind, route[index], target_id, view["id"])
	option.value = value
	option.distance = index
	option.aim_kind = aim_kind
	option.aim_id = target_id
	option.aim_position = position
	out.append(option)
