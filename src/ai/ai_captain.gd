class_name AICaptain
extends RefCounted
## One AI captain. Reads only an Observation and returns commands; it never
## touches the VoyageState. Decides every DECISION_TICKS ticks, all its ships on
## the same tick, at an offset given by the captain's slot. A command goes out
## for a ship only when its option changed, or it has no order and no action.
## Own SeededRandom from hash([sim seed, captain id]); state.rng is never used.
##
## T7b: all ships are planned together (FleetPlanner: no two ships share a
## target) and at most one ship buys another ship per decision.
##
## T7: every present, reachable target becomes an AiOption scored by
## OptionScorer with the captain's Personality weights; the best wins (ties:
## lower kind, target id, ship id). A ship carrying cargo that could not get
## home in time always banks.
##
## M4-T7: a trailing captain's ships also score bottles in sight (BOTTLE); a
## bottle chased into an active fog bank is kept out of sight (kept_bottle).
## Spots revealed by bottles or the treasure reveal event arrive through
## Observation.treasure and are scored like any known spot.
##
## M2e: crates (wood), wrecks and treasure are ordered with a WorkSiteCommand and
## the sim plans the stop. For scoring, a site close to a ship (BeachPlanner.is_close)
## uses the stop BeachPlanner.pick would take from the ship's cell (one flood per
## ship and decision), a far site its reference stop. Options of one site compare
## equal wherever the plan stop is, and nothing is resent to a ship that already
## works the site.

const DECISION_TICKS: int = 10
## How long a site the ship found gone is not chosen again (30 s).
const GONE_TICKS: int = 600
## A target's (merchant or rival ship) velocity is estimated from its sightings
## on consecutive decisions, DECISION_TICKS apart. A sighting is kept for one
## decision the target is out of sight, so one missed decision still gives an
## estimate (gap of two decisions); a larger gap gives none. Start value,
## decisions.md (M3-T19).
const VELOCITY_MAX_GAP_TICKS: int = 2 * DECISION_TICKS

var captain_id: int = -1
var rng: SeededRandom
## Scoring weights (Personality data); T9 sets them from the five personalities.
var weights: Dictionary = Personality.DEFAULT.duplicate()
## Personality name (T9) and difficulty level name (T10, see Difficulty).
var personality: String = ""
var difficulty: String = ""
## Difficulty data in use (Difficulty.NONE until `set_difficulty`).
var _level: Dictionary = Difficulty.NONE.duplicate()
## ship id -> AiOption waiting out the reaction delay, and the tick it first won.
var _pending: Dictionary = {}
var _pending_since: Dictionary = {}
## Decision phase offset.
var _slot: int = 0
var _path: AiPath
## ship id -> AiOption last chosen.
var _options: Dictionary = {}
## ship id -> tick the option was decided.
var _decided_at: Dictionary = {}
## M3-T19 aim lead: "merchant:id" / "ship:id" -> {position, tick} seen on the
## last decision and -> estimated velocity (tiles/s).
var _seen: Dictionary = {}
var _velocity: Dictionary = {}
## Own ship id -> aim lead in that ship's last TargetCommand (a ship has one
## target at a time, so the key is the ship, not the target).
var _lead_sent: Dictionary = {}
## Ship id -> its BANK option when build_options held it back (the ship had
## other options); think() uses it for a ship left without a plan entry.
var _spare_bank: Dictionary = {}
## M4-T7 keep course: bottle id -> {id, tile, expires_tick} as last seen. A
## bottle out of sight is kept only while kept_bottle allows it.
var _bottle_memory: Dictionary = {}
## Bottle id -> expires_tick of bottles an own ship stood on that were still
## there (nothing left to reveal); never chased again, forgotten on expiry.
var _dead_bottles: Dictionary = {}
## M2e, per voyage (the map never changes): "kind:id" -> Array[BeachOption] and
## site tile -> IslandSite (or null).
var _candidates: Dictionary = {}
## M2e: "kind:id" of a work site this captain's ship ordered and then found idle
## without a plan (taken, rejected or finished) -> the tick it was noticed. Such a
## site is not chosen again for GONE_TICKS, or until a crate is seen present again;
## otherwise a crate fetched out of sight keeps looking present and the ship stalls.
var _gone: Dictionary = {}
## Shared by all of this captain's ships (one ship leaving a partly looted wreck blocks
## an empty sibling for GONE_TICKS) and never pruned: expired keys are just ignored.
## ship id -> "kind:id" of the work site last ordered or observed planned.
var _last_work: Dictionary = {}
var _now: int = 0
var _islands: Dictionary = {}


func _init(captain_id_in: int, slot: int, sim_seed: int, path: AiPath) -> void:
	captain_id = captain_id_in
	_slot = slot
	_path = path
	rng = SeededRandom.new(hash([sim_seed, captain_id_in]))


## Sets the difficulty level by name ("" = none: no delay, no error, no second-best).
func set_difficulty(level: String) -> void:
	difficulty = level
	_level = Difficulty.by_name(level)


func is_decision_tick(tick: int) -> bool:
	return tick % DECISION_TICKS == _slot % DECISION_TICKS


func current_option(ship_id: int) -> AiOption:
	return _options.get(ship_id, null)


func decided_at(ship_id: int) -> int:
	return _decided_at.get(ship_id, -1)


## Commands for this tick (empty off the decision tick), ships in id order.
func think(tick: int, observation: Observation) -> Array[Command]:
	var out: Array[Command] = []
	if observation == null:
		return out
	_note_dead_bottles(observation)  # every tick: a ship may pass over a bottle between decisions
	if not is_decision_tick(tick):
		return out
	_now = tick
	_track_targets(tick, observation)
	_note_gone_sites(observation)
	_remember_bottles(observation)
	var buyer_id: int = FleetPlanner.buyer(observation, weights)
	var reserved: Dictionary = {}
	for view: Dictionary in observation.own_ships:
		if view["drenched"] or view["id"] == buyer_id:
			# The sim rejects orders while drenched; decide again next time. Its
			# target stays reserved so a sibling does not take it. The buyer
			# spends this decision on the purchase.
			var held: AiOption = _options.get(view["id"], null)
			if held != null and held.target_key() != "":
				reserved[held.target_key()] = true
	var options_by_ship: Dictionary = {}
	_spare_bank.clear()
	for view: Dictionary in observation.own_ships:
		if not view["drenched"] and view["id"] != buyer_id:
			options_by_ship[view["id"]] = build_options(view, observation, reserved)
	var plan: Dictionary = FleetPlanner.assign(options_by_ship, reserved)
	# A loaded ship that lost every target to a sibling heads home, not idles.
	for ship_id: int in options_by_ship:
		if not plan.has(ship_id) and _spare_bank.has(ship_id):
			plan[ship_id] = _spare_bank[ship_id]
	_apply_difficulty(tick, observation, plan, options_by_ship)
	if buyer_id != -1:
		out.append(_buy(tick, buyer_id))
	for view: Dictionary in observation.own_ships:
		if view["drenched"] or view["id"] == buyer_id:
			continue
		var option: AiOption = plan.get(view["id"], null)
		if option == null:
			option = AiOption.make(AiOption.Kind.IDLE, view["cell"], -1, view["id"])
		var previous: AiOption = _options.get(view["id"], null)
		var changed: bool = not option.same_as(previous)
		var idle_ship: bool = not view["has_order"] \
				and view["action_kind"] == Ship.ActionKind.NONE
		_options[view["id"]] = option
		if changed:
			_decided_at[view["id"]] = tick
		if option.kind == AiOption.Kind.IDLE:
			# A target whose goal is gone and nothing else to do: stop.
			if changed and previous != null and previous.has_target() and view["has_order"]:
				out.append(_cancel(tick, view["id"]))
			continue
		if option.is_combat():
			_combat_commands(tick, view, option, observation, changed or idle_ship, out)
			continue
		if option.work_kind != "":
			# Already planned or running for this site: leave it, so progress is kept.
			if not _works_site(view, option) and (changed or idle_ship):
				out.append(_work(tick, view["id"], option.work_kind, option.target_id))
				_last_work[view["id"]] = option.work_kind + ":" + str(option.target_id)
			continue
		var is_claim: bool = option.kind == AiOption.Kind.CLAIM_ISLAND
		var there: bool = view["stopped"] and view["cell"] == option.cell
		# Standing on a dock is not claiming: only a CLAIM order starts the work.
		if there and (not is_claim or view["has_claim_order"]):
			continue  # already there: working, banking or waiting
		if changed or idle_ship or (is_claim and there):
			if option.kind == AiOption.Kind.CLAIM_ISLAND:
				out.append(_claim(tick, view["id"], option.target_id))
			else:
				out.append(_sail(tick, view["id"], option.cell))
	# Any other order sent here replaces the ship's work order: forget its old site.
	for cmd: Command in out:
		if cmd is ShipCommand and not cmd is WorkSiteCommand:
			_last_work.erase((cmd as ShipCommand).ship_id)
	return out


## Difficulty (T10) on the plan, ships in id order. A new best option must keep
## winning for the reaction delay before the ship's order changes (the old one
## is kept while it is still a valid, untaken option). When it takes effect, the
## second-best option is taken instead with the level's probability. Draws come
## only from this captain's rng. With no level set the plan is left alone.
func _apply_difficulty(tick: int, observation: Observation, plan: Dictionary,
		options_by_ship: Dictionary) -> void:
	var delay: int = _level["reaction_ticks"]
	var second: float = _level["second_best"]
	if delay <= 0 and second <= 0.0:
		return
	for view: Dictionary in observation.own_ships:
		var id: int = view["id"]
		var best: AiOption = plan.get(id, null)
		var previous: AiOption = _options.get(id, null)
		if best == null or previous == null or best.same_as(previous):
			_pending.erase(id)
			continue
		if delay > 0 and _still_valid(previous, id, plan, options_by_ship):
			var waiting: AiOption = _pending.get(id, null)
			if waiting == null or not waiting.same_as(best):
				_pending[id] = best
				_pending_since[id] = tick
			if tick - int(_pending_since[id]) < delay:
				plan[id] = previous
				continue
		_pending.erase(id)
		if second > 0.0 and rng.randf() < second:
			var alt: AiOption = _second_best(id, best, plan, options_by_ship)
			if alt != null:
				plan[id] = alt


## True if `option` is still one of the ship's options and no other ship's plan
## entry already holds its target.
func _still_valid(option: AiOption, ship_id: int, plan: Dictionary,
		options_by_ship: Dictionary) -> bool:
	var found: bool = false
	for o: AiOption in options_by_ship.get(ship_id, []):
		if o.same_as(option):
			found = true
			break
	return found and not _held_by_other(option.target_key(), ship_id, plan)


func _held_by_other(key: String, ship_id: int, plan: Dictionary) -> bool:
	if key == "":
		return false
	for other_id: int in plan:
		if other_id != ship_id and (plan[other_id] as AiOption).target_key() == key:
			return true
	return false


## The best-scoring option of the ship other than `best` whose target no other
## ship's plan entry holds; null if there is none.
func _second_best(ship_id: int, best: AiOption, plan: Dictionary,
		options_by_ship: Dictionary) -> AiOption:
	var alt: AiOption = null
	for o: AiOption in options_by_ship.get(ship_id, []):
		if not o.same_as(best) and not _held_by_other(o.target_key(), ship_id, plan) \
				and AiOption.better(o, alt):
			alt = o
	return alt


## Sail toward a combat option's cell (when it is new, changed or the ship is
## idle and not there yet) and aim when the target is in range.
func _combat_commands(tick: int, view: Dictionary, option: AiOption, observation: Observation,
		resail: bool, out: Array[Command]) -> void:
	var there: bool = view["stopped"] and view["cell"] == option.cell
	if resail and not there:
		out.append(_sail(tick, view["id"], option.cell))
	if not CombatOptions.in_target_range(view, option, observation):
		return
	var lead: Vector2 = aim_lead(view, option)
	var drifted: bool = lead.distance_to(_lead_sent.get(view["id"], Vector2.ZERO)) \
			> CombatOptions.LEAD_RESEND_TILES
	if not CombatOptions.aims_at(view, option) or drifted:
		out.append(_target(tick, view["id"], option.aim_kind, option.aim_id, lead))
		_lead_sent[view["id"]] = lead


## Aim lead for the option's target (merchant or rival ship) from its estimated
## velocity; zero for a target seen only once.
func aim_lead(view: Dictionary, option: AiOption) -> Vector2:
	var key: String = option.aim_kind + ":" + str(option.aim_id)
	return CombatOptions.lead_offset(view["position"], option.aim_position,
			_velocity.get(key, Vector2.ZERO))


## Updates sightings and velocities of merchants and rival ships ("merchant:id",
## "ship:id") from this decision's observation. A sighting is dropped once it is
## VELOCITY_MAX_GAP_TICKS old.
func _track_targets(tick: int, observation: Observation) -> void:
	var seen: Dictionary = {}
	var velocity: Dictionary = {}
	for m: Dictionary in observation.merchants:
		_track_one(TargetCommand.KIND_MERCHANT + ":" + str(m["id"]), m["position"], tick,
				seen, velocity)
	for r: Dictionary in observation.other_ships:
		_track_one(TargetCommand.KIND_SHIP + ":" + str(r["id"]), r["position"], tick,
				seen, velocity)
	# A target out of sight now keeps its last sighting for one more decision.
	for key: String in _seen:
		if not seen.has(key) and tick - int(_seen[key]["tick"]) < VELOCITY_MAX_GAP_TICKS:
			seen[key] = _seen[key]
	_seen = seen
	_velocity = velocity


func _track_one(key: String, position: Vector2, tick: int, seen: Dictionary,
		velocity: Dictionary) -> void:
	seen[key] = {"position": position, "tick": tick}
	var before: Dictionary = _seen.get(key, {})
	var gap: int = tick - int(before.get("tick", tick))
	if gap > 0 and gap <= VELOCITY_MAX_GAP_TICKS:
		velocity[key] = (position - (before["position"] as Vector2)) \
				/ (float(gap) / float(SimConstants.TICKS_PER_SECOND))


## Marks a bottle dead when an own ship is on its tile and it is still there (the
## sim takes a bottle on the tick a ship enters its cell unless nothing is left
## to reveal); drops dead entries once they have expired.
func _note_dead_bottles(observation: Observation) -> void:
	for id: int in _dead_bottles.keys():
		if int(_dead_bottles[id]) <= observation.tick:
			_dead_bottles.erase(id)
	for bottle: Dictionary in observation.bottles:
		for own: Dictionary in observation.own_ships:
			if own["cell"] == bottle["tile"]:
				_dead_bottles[bottle["id"]] = bottle["expires_tick"]


## True if the bottle is known to have nothing left to reveal (see _note_dead_bottles).
func is_dead_bottle(bottle_id: int) -> bool:
	return _dead_bottles.has(bottle_id)


## Keeps the bottles in sight now plus the remembered ones kept_bottle still allows.
func _remember_bottles(observation: Observation) -> void:
	var memory: Dictionary = {}
	for bottle: Dictionary in observation.bottles:
		memory[bottle["id"]] = bottle
	for id: int in _bottle_memory:
		if not memory.has(id) and kept_bottle(_bottle_memory[id], observation):
			memory[id] = _bottle_memory[id]
	_bottle_memory = memory


## Bottles a ship may sail to: those in sight plus remembered ones kept by
## kept_bottle (fog bank keep course), sorted by id.
func known_bottles(observation: Observation) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var in_sight: Dictionary = {}
	for bottle: Dictionary in observation.bottles:
		out.append(bottle)
		in_sight[bottle["id"]] = true
	for id: int in _bottle_memory:
		if not in_sight.has(id) and kept_bottle(_bottle_memory[id], observation):
			out.append(_bottle_memory[id])
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["id"] < b["id"])
	return out


## Fog bank "keep course" (M4-T7): a bottle out of sight is still sailed to while
## a ship of this captain has it as its current option, a fog bank is active,
## the bottle lies inside it, it has not expired, and no own ship is within
## FOG_BANK_VISION of it (from there it would be seen if it were still there).
## Crates, wrecks, treasure and docks need no memory: Observation keeps them
## while out of sight. Chase targets (merchants, rival ships, dropped crates)
## follow the existing rules: out of sight means no option.
func kept_bottle(bottle: Dictionary, observation: Observation) -> bool:
	var centre: Vector2 = Vector2(bottle["tile"]) + Vector2(0.5, 0.5)
	if int(bottle["expires_tick"]) <= observation.tick or not observation.in_fog_bank(centre):
		return false
	var targeted: bool = false
	for ship_id: int in _options:
		var option: AiOption = _options[ship_id]
		if option.kind == AiOption.Kind.BOTTLE and option.target_id == bottle["id"]:
			targeted = true
	if not targeted:
		return false
	for view: Dictionary in observation.own_ships:
		if FogSystem.in_vision(centre - (view["position"] as Vector2),
				SimConstants.FOG_BANK_VISION):
			return false
	return true


## The best option for one ship, or IDLE. `taken` holds target keys already
## picked by this captain's other ships on this decision.
func choose(view: Dictionary, observation: Observation, taken: Dictionary) -> AiOption:
	var options: Array[AiOption] = build_options(view, observation, taken)
	var best: AiOption = null
	for option: AiOption in options:
		if AiOption.better(option, best):
			best = option
	if best == null:
		return AiOption.make(AiOption.Kind.IDLE, view["cell"], -1, view["id"])
	return best


## Every present, reachable target as a scored option (unsorted), plus BANK and
## BUY_SHIP when they apply. A carrying ship that must head home gets only BANK.
## M3-T19: a non-forced BANK needs a minimum load or short time (see
## OptionScorer.bank_allowed), unless the ship is on the home dock or has no
## other option. While the captain saves for a ship (FleetPlanner.wants_ship)
## the purse of its richest ship (FleetPlanner.saver) is not banked.
func build_options(view: Dictionary, observation: Observation, taken: Dictionary) -> Array[AiOption]:
	var out: Array[AiOption] = []
	var cell: Vector2i = view["cell"]
	var speed: float = view["speed"]
	var cargo: Array = view["cargo"]
	var free: int = view["slots"] - cargo.size()
	var carried: float = float(cargo.size()) * OptionScorer.ITEM_VALUE + float(view["purse"])
	var carrying: bool = not cargo.is_empty() or view["purse"] > 0
	var time_left_s: float = float(observation.duration_ticks - observation.tick) \
			/ float(SimConstants.TICKS_PER_SECOND)
	var total_s: float = float(observation.duration_ticks) / float(SimConstants.TICKS_PER_SECOND)
	var fill: float = float(cargo.size()) / float(maxi(view["slots"], 1))
	var home_steps: int = _path.length(cell, observation.home_dock)
	# The expansion bonus only helps while another ship could still be bought.
	var wants_harbour: bool = observation.own_ships.size() < FleetRules.MAX_SHIPS \
			and not FleetPlanner.holds_harbour(observation)
	var saving: bool = FleetPlanner.wants_ship(observation, weights)
	var extra: Dictionary = {"carried_value": carried, "cargo_fill": fill,
		"time_left_s": time_left_s, "total_s": total_s, "forced": false}

	var bank: AiOption = null
	var bank_now: bool = false  # false: BANK only if nothing else is offered
	if carrying and home_steps >= 0:
		if OptionScorer.forced_bank(home_steps, speed, time_left_s):
			var forced_extra: Dictionary = extra.duplicate()
			forced_extra["forced"] = true
			return [_scored(AiOption.Kind.BANK, observation.home_dock, -1, view, carried,
					home_steps, observation, forced_extra)] as Array[AiOption]
		var keeps_purse: bool = saving and view["id"] == FleetPlanner.saver(observation)
		var to_bank: float = bank_load(view, keeps_purse)
		if to_bank > 0.0:
			bank = _scored(AiOption.Kind.BANK, observation.home_dock, -1, view, to_bank,
					home_steps, observation, extra)
			# On the home dock it is already unloading: let it finish.
			bank_now = home_steps == 0 \
					or OptionScorer.bank_allowed(to_bank, home_steps, speed, time_left_s, weights)
	var buy: AiOption = _buy_option(view, observation, taken, saving, extra)
	if buy != null:
		out.append(buy)

	var targets: Array[Dictionary] = []  # {kind, id, cell, value, work_s, [work_kind, tile]}
	for crate: Dictionary in observation.crates:
		if free > 0 and crate["present"]:
			var crate_target: Dictionary = {"kind": AiOption.Kind.CRATE, "id": crate["id"],
				"cell": crate["landing"], "value": OptionScorer.ITEM_VALUE,
				"work_s": OptionScorer.crate_work_s(crate["kind"],
						crate.get("walk_tiles", 0), crate.get("boat_tiles", 0))}
			if crate["kind"] == "wood":  # fish are taken by sailing over them
				crate_target["work_kind"] = WorkSiteCommand.KIND_CRATE
				crate_target["tile"] = crate["tile"]
			targets.append(crate_target)
	for wreck: Dictionary in observation.wrecks:
		var value: float = OptionScorer.wreck_value(wreck["gold"], (wreck["cargo"] as Array).size(),
				free, wreck["map_piece"])
		if value > 0.0:
			targets.append({"kind": AiOption.Kind.WRECK, "id": wreck["id"],
				"cell": wreck["landing"], "value": value,
				"work_s": OptionScorer.salvage_work_s(wreck.get("boat_tiles", 0)),
				"work_kind": WorkSiteCommand.KIND_WRECK, "tile": wreck["tile"]})
	for spot: Dictionary in observation.treasure:
		targets.append({"kind": AiOption.Kind.TREASURE, "id": spot["id"],
			"cell": spot["access"], "value": OptionScorer.TREASURE_VALUE,
			"work_s": OptionScorer.dig_work_s(spot["walk_tiles"], spot.get("boat_tiles", 0)),
			"work_kind": WorkSiteCommand.KIND_TREASURE, "tile": spot["tile"]})
	var closest: Dictionary = _plan_close_sites(view, targets)  # "kind:id" -> BeachOption or null
	for claim: Dictionary in observation.claims:
		if claim["owner"] != observation.captain_id:
			targets.append({"kind": AiOption.Kind.CLAIM_ISLAND, "id": claim["island_id"],
				"cell": claim["dock"], "value": 0.0, "work_s": OptionScorer.CLAIM_WORK_S})

	for t: Dictionary in targets:
		var probe := AiOption.make(t["kind"], t["cell"], t["id"], view["id"])
		if taken.has(probe.target_key()):
			continue
		if t.has("work_kind"):
			var site_key: String = t["work_kind"] + ":" + str(t["id"])
			if _is_gone(site_key):
				continue
			if closest.has(site_key):
				var plan: BeachOption = closest[site_key]
				if plan == null:
					continue  # no candidate, or none the ship can reach: skip the site
				t["cell"] = plan.stop
				t["work_s"] = _plan_work_s(t["work_kind"], plan)
		var steps: int = _path.length(cell, t["cell"])
		if steps < 0:
			continue
		var value: float = t["value"]
		if t["kind"] == AiOption.Kind.CLAIM_ISLAND:
			var travel_s: float = float(steps) / maxf(speed, 0.01)
			if travel_s + OptionScorer.CLAIM_WORK_S > time_left_s:
				continue  # the flag would not go up before the voyage ends
			value = OptionScorer.claim_value(time_left_s, travel_s, weights,
					wants_harbour)
		else:
			# Picking this up must still leave time to bank it.
			var back: int = _path.length(t["cell"], observation.home_dock)
			if back >= 0 and OptionScorer.forced_bank(steps + back, speed,
					time_left_s - t["work_s"]):
				continue
		var scored: AiOption = _scored(t["kind"], t["cell"], t["id"], view, value, steps,
				observation, extra)
		scored.work_kind = t.get("work_kind", "")
		out.append(scored)
	var explore_weight: float = Personality.weight(weights, "explore")
	for f: Dictionary in observation.frontier:
		var key := AiOption.make(AiOption.Kind.EXPLORE, f["cell"], -1, view["id"])
		var steps: int = _path.length(cell, f["cell"])
		if explore_weight <= 0.0 or taken.has(key.target_key()) or steps <= 0:
			continue
		# Exploring is no use when there is no time to bank what it finds.
		var back_steps: int = _path.length(f["cell"], observation.home_dock)
		if back_steps >= 0 and OptionScorer.forced_bank(steps + back_steps, speed, time_left_s):
			continue
		out.append(_scored(AiOption.Kind.EXPLORE, f["cell"], -1, view,
				float(f["new_cells"]) / OptionScorer.EXPLORE_CELLS_PER_GOLD * explore_weight,
				steps, observation, extra))
	if observation.trailing:
		for bottle: Dictionary in known_bottles(observation):
			var bottle_option: AiOption = _bottle_option(view, bottle, observation, taken,
					time_left_s, extra)
			if bottle_option != null:
				out.append(bottle_option)
	for option: AiOption in CombatOptions.candidates(view, observation, weights, _path, taken):
		_score_combat(option, view, observation, extra)
		# A fight that does not pay (value after risk) is not worth a trip.
		if option.score > 0.0:
			out.append(option)
	# A loaded ship with nothing else to do heads home rather than idling.
	if bank != null and (bank_now or out.is_empty()):
		out.append(bank)
	elif bank != null:
		_spare_bank[view["id"]] = bank
	return out


## Learns which ordered sites are gone: a ship with no order and no action whose
## last work site is no longer its plan finished it, or the order was refused.
## A crate seen present again is forgotten.
func _note_gone_sites(observation: Observation) -> void:
	for view: Dictionary in observation.own_ships:
		var key: String = ""
		if view["work_kind"] != "":
			key = view["work_kind"] + ":" + str(view["work_id"])
		var last: String = _last_work.get(view["id"], "")
		if key != "":
			_last_work[view["id"]] = key
		elif last != "" and view["has_order"]:
			# Replaced by a sail, claim or other order (or still waiting for its plan
			# to be set): the old site is not gone, forget it.
			_last_work.erase(view["id"])
		elif last != "" and view["action_kind"] == Ship.ActionKind.NONE:
			_gone[last] = _now
			_last_work.erase(view["id"])
	for crate: Dictionary in observation.crates:
		if crate["present"] and crate.get("in_sight", false):
			_gone.erase(WorkSiteCommand.KIND_CRATE + ":" + str(crate["id"]))


func _is_gone(site_key: String) -> bool:
	return _gone.has(site_key) and _now - _gone[site_key] < GONE_TICKS


## For the work targets close to the ship (BeachPlanner.is_close): "kind:id" -> the
## BeachOption the sim would plan from the ship's cell, or null if there is no
## candidate or none is reachable. Far targets are left out (they use their
## reference stop). One flood from the ship's cell serves every close target.
func _plan_close_sites(view: Dictionary, targets: Array[Dictionary]) -> Dictionary:
	var out: Dictionary = {}
	var map: SeaMap = _path.map()
	var close: Array[Dictionary] = []
	var all: Array[BeachOption] = []
	for t: Dictionary in targets:
		if not t.has("work_kind"):
			continue
		var tile: Vector2i = t["tile"]
		if not _islands.has(tile):
			_islands[tile] = BeachPlanner.island_of(map, tile)
		if not BeachPlanner.is_close(map, _islands[tile], view["position"]):
			continue
		var key: String = t["work_kind"] + ":" + str(t["id"])
		if not _candidates.has(key):
			_candidates[key] = BeachPlanner.candidates(map, tile, WorkOrders.cap_walk(t["work_kind"]),
				WorkOrders.fixed_ticks(t["work_kind"]), {},
				t["work_kind"] != WorkSiteCommand.KIND_CRATE)
		close.append({"key": key, "options": _candidates[key]})
		all.append_array(_candidates[key])
	if close.is_empty():
		return out
	var field: DistanceField = BeachPlanner.reach_field(map, view["cell"], all)
	var reachable: Callable = func(c: Vector2i) -> bool: return field.is_reachable(c)
	for entry: Dictionary in close:
		out[entry["key"]] = BeachPlanner.pick(entry["options"], view["cell"], reachable)
	return out


## Work seconds of a site worked from `plan` (boat and walk of the plan).
static func _plan_work_s(work_kind: String, plan: BeachOption) -> float:
	match work_kind:
		WorkSiteCommand.KIND_WRECK:
			return OptionScorer.salvage_work_s(plan.boat)
		WorkSiteCommand.KIND_CRATE:
			return OptionScorer.crate_work_s("wood", plan.walk, plan.boat)
	return OptionScorer.dig_work_s(plan.walk, plan.boat)


## True if the ship already has a work plan for the option's site, or is working
## it (a salvage, fetch or dig of that site in progress).
static func _works_site(view: Dictionary, option: AiOption) -> bool:
	if view["work_kind"] == option.work_kind and view["work_id"] == option.target_id:
		return true
	var action: int = {WorkSiteCommand.KIND_WRECK: Ship.ActionKind.SALVAGE,
		WorkSiteCommand.KIND_CRATE: Ship.ActionKind.FETCH,
		WorkSiteCommand.KIND_TREASURE: Ship.ActionKind.DIG}[option.work_kind]
	return view["action_kind"] == action and view["action_target_id"] == option.target_id


## Gold-equivalent a BANK would unload: the cargo, plus the purse unless the
## ship keeps it to buy a ship (FleetPlanner.saver while the captain saves).
static func bank_load(view: Dictionary, keeps_purse: bool) -> float:
	var value: float = float((view["cargo"] as Array).size()) * OptionScorer.ITEM_VALUE
	if not keeps_purse:
		value += float(view["purse"])
	return value


## BUY_SHIP (M3-T19): a ship carrying the price sails to the nearest held
## harbour dock (ties: claim order) while the captain saves for a ship. Only
## one ship per captain goes (target key "buy"). Null when it does not apply.
func _buy_option(view: Dictionary, observation: Observation, taken: Dictionary,
		saving: bool, extra: Dictionary) -> AiOption:
	if not saving or view["purse"] < FleetRules.SHIP_PRICE or taken.has("buy"):
		return null
	var best: Dictionary = {}
	var best_steps: int = -1
	for entry: Dictionary in FleetPlanner.buy_docks(observation):
		var steps: int = _path.length(view["cell"], entry["dock"])
		if steps >= 0 and (best_steps < 0 or steps < best_steps):
			best = entry
			best_steps = steps
	if best.is_empty():
		return null
	return _scored(AiOption.Kind.BUY_SHIP, best["dock"], best["island_id"], view,
			FleetPlanner.ship_value(weights), best_steps, observation, extra)


## BOTTLE (M4-T7, only offered while the captain trails): sail to the bottle's
## tile, worth OptionScorer.BOTTLE_VALUE. Null when a sibling has it (taken),
## when an own ship sits or once sat on its tile (the sim left it there, so there
## is nothing left to reveal; _dead_bottles), when there is no path, when the ship would arrive
## on or after its expires_tick, or when there would be no time left to bank.
func _bottle_option(view: Dictionary, bottle: Dictionary, observation: Observation,
		taken: Dictionary, time_left_s: float, extra: Dictionary) -> AiOption:
	var tile: Vector2i = bottle["tile"]
	var option := AiOption.make(AiOption.Kind.BOTTLE, tile, bottle["id"], view["id"])
	if taken.has(option.target_key()) or _dead_bottles.has(bottle["id"]):
		return null
	for own: Dictionary in observation.own_ships:
		if own["cell"] == tile:
			return null
	var steps: int = _path.length(view["cell"], tile)
	if steps <= 0:
		return null
	var speed: float = maxf(view["speed"], 0.01)
	var arrive_tick: int = observation.tick \
			+ ceili(float(steps) / speed * float(SimConstants.TICKS_PER_SECOND))
	if arrive_tick >= int(bottle["expires_tick"]):
		return null
	var back: int = _path.length(tile, observation.home_dock)
	if back >= 0 and OptionScorer.forced_bank(steps + back, speed, time_left_s):
		return null
	return _scored(AiOption.Kind.BOTTLE, tile, bottle["id"], view, OptionScorer.BOTTLE_VALUE,
			steps, observation, extra)


func _scored(kind: int, cell: Vector2i, target_id: int, view: Dictionary, value: float,
		steps: int, observation: Observation, extra: Dictionary) -> AiOption:
	var option := AiOption.make(kind, cell, target_id, view["id"])
	option.value = value
	_finish(option, steps, _rivals_near(cell, observation), extra)
	return option


## Scores a combat option from CombatOptions (value and distance already set).
## A chased rival does not count as a threat to itself, and friendly ships near
## it cancel threats.
func _score_combat(option: AiOption, view: Dictionary, observation: Observation,
		extra: Dictionary) -> void:
	var rivals: int = _rivals_near(option.cell, observation)
	if option.kind == AiOption.Kind.CHASE_RIVAL:
		rivals = maxi(_rivals_around(option.aim_position, observation) - 1
			- CombatOptions.friends_near(observation, view["id"], option.aim_position), 0)
	_finish(option, option.distance, rivals, extra)


func _finish(option: AiOption, steps: int, rivals: int, extra: Dictionary) -> void:
	var kind: int = option.kind
	var value: float = option.value
	option.risk = OptionScorer.risk_from_rivals(rivals)
	var inputs: Dictionary = extra.duplicate()
	inputs["kind"] = kind
	inputs["value"] = value
	inputs["distance"] = float(steps)
	inputs["risk"] = option.risk
	option.cost = OptionScorer.risk_term(option.risk, inputs["carried_value"], weights)
	option.score = OptionScorer.score(inputs, weights)


## Visible rivals within RISK_RADIUS_TILES of the cell centre.
func _rivals_near(cell: Vector2i, observation: Observation) -> int:
	return _rivals_around(Vector2(cell) + Vector2(0.5, 0.5), observation)


## Visible rivals within RISK_RADIUS_TILES of `centre`.
func _rivals_around(centre: Vector2, observation: Observation) -> int:
	var home_centre: Vector2 = Vector2(observation.home_dock) + Vector2(0.5, 0.5)
	var n: int = 0
	for other: Dictionary in observation.other_ships:
		var at: Vector2 = other["position"]
		# Nobody can shoot inside the home zone, so a rival there is no threat.
		if other["captain_id"] != captain_id \
				and at.distance_to(centre) <= OptionScorer.RISK_RADIUS_TILES \
				and at.distance_to(home_centre) > SimConstants.HOME_ZONE_TILES:
			n += 1
	return n


func _cancel(tick: int, ship_id: int) -> CancelCommand:
	var c := CancelCommand.new()
	c.captain_id = captain_id
	c.ship_id = ship_id
	c.tick = tick
	return c


func _sail(tick: int, ship_id: int, target: Vector2i) -> SailToCommand:
	var c := SailToCommand.new()
	c.captain_id = captain_id
	c.ship_id = ship_id
	c.tick = tick
	c.target = target
	return c


## Aims at the target plus `lead` plus the level's aim error, kept within the
## sim's offset limit.
func _target(tick: int, ship_id: int, kind: String, target_id: int,
		lead: Vector2 = Vector2.ZERO) -> TargetCommand:
	var c := TargetCommand.new()
	c.captain_id = captain_id
	c.ship_id = ship_id
	c.tick = tick
	c.target_kind = kind
	c.target_id = target_id
	var offset: Vector2 = lead
	if _level["aim_error"] > 0.0:
		offset += Difficulty.aim_offset(rng, _level["aim_error"])
	c.aim_offset = offset.limit_length(CombatOptions.MAX_AIM_TILES)
	return c


func _buy(tick: int, ship_id: int) -> BuyShipCommand:
	var c := BuyShipCommand.new()
	c.captain_id = captain_id
	c.ship_id = ship_id
	c.tick = tick
	return c


func _work(tick: int, ship_id: int, kind: String, site_id: int) -> WorkSiteCommand:
	var c := WorkSiteCommand.new()
	c.captain_id = captain_id
	c.ship_id = ship_id
	c.tick = tick
	c.site_kind = kind
	c.site_id = site_id
	return c


func _claim(tick: int, ship_id: int, island_id: int) -> ClaimCommand:
	var c := ClaimCommand.new()
	c.captain_id = captain_id
	c.ship_id = ship_id
	c.tick = tick
	c.island_id = island_id
	return c
