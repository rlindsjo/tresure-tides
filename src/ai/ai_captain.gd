class_name AICaptain
extends RefCounted
## One AI captain. Reads only an Observation and returns commands; it never
## touches the VoyageState. Decides every DECISION_TICKS ticks, all its ships on
## the same tick, at an offset given by the captain's slot. A command goes out
## for a ship only when its option changed, or it has no order and no action.
## Own SeededRandom from hash([sim seed, captain id]); state.rng is never used.
##
## Baseline (T6): the nearest present crate or wreck with loot by path length;
## home to bank when the cargo is full, time is nearly up, or nothing is left.

const DECISION_TICKS: int = 10
## Spare time kept when judging "time nearly up" (3 s).
const HOME_MARGIN_TICKS: int = 60

var captain_id: int = -1
var rng: SeededRandom
## Placeholders for T9 (personality) and T10 (difficulty); unused in the baseline.
var personality: String = ""
var difficulty: String = ""
## Decision phase offset; T7 reads it when scoring needs the captain's slot.
var _slot: int = 0
var _path: AiPath
## ship id -> AiOption last chosen.
var _options: Dictionary = {}
## ship id -> tick the option was decided.
var _decided_at: Dictionary = {}


func _init(captain_id_in: int, slot: int, sim_seed: int, path: AiPath) -> void:
	captain_id = captain_id_in
	_slot = slot
	_path = path
	rng = SeededRandom.new(hash([sim_seed, captain_id_in]))


func is_decision_tick(tick: int) -> bool:
	return tick % DECISION_TICKS == _slot % DECISION_TICKS


func current_option(ship_id: int) -> AiOption:
	return _options.get(ship_id, null)


func decided_at(ship_id: int) -> int:
	return _decided_at.get(ship_id, -1)


## Commands for this tick (empty off the decision tick), ships in id order.
func think(tick: int, observation: Observation) -> Array[Command]:
	var out: Array[Command] = []
	if observation == null or not is_decision_tick(tick):
		return out
	var taken: Dictionary = {}
	for view: Dictionary in observation.own_ships:
		if view["drenched"]:
			# The sim rejects orders while drenched; decide again next time. Its
			# target stays reserved so a sibling does not take it.
			var held: AiOption = _options.get(view["id"], null)
			if held != null and held.target_key() != "":
				taken[held.target_key()] = true
			continue
		var option: AiOption = choose(view, observation, taken)
		if option == null:
			option = AiOption.make(AiOption.Kind.IDLE, view["cell"])
		if option.target_key() != "":
			taken[option.target_key()] = true
		var previous: AiOption = _options.get(view["id"], null)
		var changed: bool = not option.same_as(previous)
		var idle_ship: bool = not view["has_order"] \
				and view["action_kind"] == Ship.ActionKind.NONE
		_options[view["id"]] = option
		if changed:
			_decided_at[view["id"]] = tick
		if option.kind == AiOption.Kind.IDLE:
			# A collect order whose target is gone and has nothing else to do: stop.
			if changed and previous != null and previous.kind == AiOption.Kind.COLLECT \
					and view["has_order"]:
				out.append(_cancel(tick, view["id"]))
			continue
		if view["stopped"] and view["cell"] == option.cell:
			continue  # already there: working, banking or waiting
		if changed or idle_ship:
			out.append(_sail(tick, view["id"], option.cell))
	return out


## The hook T7 replaces with scoring. `taken` holds target keys already picked by
## this captain's other ships on this decision.
func choose(view: Dictionary, observation: Observation, taken: Dictionary) -> AiOption:
	var cargo: Array = view["cargo"]
	var carrying: bool = not cargo.is_empty() or view["purse"] > 0
	var idle: AiOption = AiOption.make(AiOption.Kind.IDLE, view["cell"])
	var home: AiOption = AiOption.make(AiOption.Kind.HOME, observation.home_dock)
	if cargo.size() >= view["slots"] or _time_nearly_up(view, observation):
		return home if carrying else idle
	var best: AiOption = _nearest_target(view, observation, taken)
	if best != null:
		return best
	return home if carrying else idle


func _time_nearly_up(view: Dictionary, observation: Observation) -> bool:
	# Path steps count a diagonal as one step, so the travel time is slightly
	# undercounted; HOME_MARGIN_TICKS absorbs that.
	var steps: int = _path.length(view["cell"], observation.home_dock)
	if steps < 0:
		return false
	var travel: int = ceili(float(steps) / view["speed"] * SimConstants.TICKS_PER_SECOND)
	return observation.duration_ticks - observation.tick <= travel + HOME_MARGIN_TICKS


func _nearest_target(view: Dictionary, observation: Observation, taken: Dictionary) -> AiOption:
	var free: int = view["slots"] - (view["cargo"] as Array).size()
	var cell: Vector2i = view["cell"]
	var candidates: Array[AiOption] = []
	for crate: Dictionary in observation.crates:
		if free > 0 and crate["present"]:
			candidates.append(AiOption.make(AiOption.Kind.COLLECT, crate["landing"], "crate",
				crate["id"]))
	for wreck: Dictionary in observation.wrecks:
		var has_cargo: bool = free > 0 and not (wreck["cargo"] as Array).is_empty()
		if wreck["gold"] > 0 or wreck["map_piece"] or has_cargo:
			candidates.append(AiOption.make(AiOption.Kind.COLLECT, wreck["landing"], "wreck",
				wreck["id"]))
	var best: Array[AiOption] = []
	var best_len: int = -1
	for option: AiOption in candidates:
		if taken.has(option.target_key()):
			continue
		var steps: int = _path.length(cell, option.cell)
		if steps < 0:
			continue
		if best_len < 0 or steps < best_len:
			best_len = steps
			best = [option] as Array[AiOption]
		elif steps == best_len:
			best.append(option)
	if best.is_empty():
		return null
	return best[0] if best.size() == 1 else best[rng.randi_range(0, best.size() - 1)]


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
