class_name AiVoyage
extends RefCounted
## A Voyage plus the AI captains of its setup (spec M3 T11; the spec calls it
## VoyageRunner, but that name is taken by the presentation node). The AI
## captains are not simulation state: each step they read an Observation of the
## current state and their commands go through Voyage.submit like a human's,
## tagged with the current tick. `commands` logs every command accepted through
## this object (AI and `submit_human`), so the voyage can be replayed with
## Voyage alone, without any AI.

var voyage: Voyage
var setup: Array[Dictionary] = []
## Every accepted command, in submission order.
var commands: Array[Command] = []
## AI commands the voyage refused (a bug in the AI).
var refused_ai_commands: int = 0

## captain id -> AICaptain
var _captains: Dictionary = {}
## captain id -> {wreck id: last seen contents} (see Observation)
var _wreck_memory: Dictionary = {}


## `ai_seed` is the voyage's sim seed (each AI derives hash([ai_seed, captain id])).
## Null if the setup does not fit the voyage.
static func around(voyage_in: Voyage, setup_in: Array[Dictionary], ai_seed: int) -> AiVoyage:
	if voyage_in == null:
		return null
	var state: VoyageState = voyage_in.get_state()
	if not VoyageSetup.is_valid(setup_in, state.captains.size()):
		return null
	var av := AiVoyage.new()
	av.voyage = voyage_in
	av.setup = setup_in.duplicate(true)
	var path := AiPath.new(state.map)
	for captain: Captain in state.captains:
		var entry: Dictionary = av.setup[captain.slot]
		if entry["controller"] != VoyageSetup.AI:
			continue
		var ai := AICaptain.new(captain.id, captain.slot, ai_seed, path)
		ai.weights = Personality.by_name(entry["personality"])
		ai.personality = entry["personality"]
		ai.set_difficulty(entry["difficulty"])
		av._captains[captain.id] = ai
	return av


## `bonuses`: the player's harbour bonuses (VoyageBonuses, slot 0 only; empty = none).
static func create(map: SeaMap, seed_value: int, duration_seconds: float,
		ship_classes: Array[int], setup_in: Array[Dictionary],
		bonuses: Dictionary = {}) -> AiVoyage:
	return around(Voyage.create(map, seed_value, duration_seconds, ship_classes, null, bonuses),
			setup_in, seed_value)


## Generates the map from map_seed (see Voyage.create_from_seed).
static func create_from_seed(map_seed: int, sim_seed: int, captain_count: int,
		duration_seconds: float, ship_classes: Array[int],
		setup_in: Array[Dictionary], bonuses: Dictionary = {}) -> AiVoyage:
	return around(Voyage.create_from_seed(map_seed, sim_seed, captain_count,
			duration_seconds, ship_classes, bonuses), setup_in, sim_seed)


func ai_captain_ids() -> Array[int]:
	var out: Array[int] = []
	for id: Variant in _captains:
		out.append(id)
	out.sort()
	return out


func ai_captain(captain_id: int) -> AICaptain:
	return _captains.get(captain_id, null)


## Submits a command for a human slot and logs it. False if refused.
func submit_human(cmd: Command) -> bool:
	if not voyage.submit(cmd):
		return false
	commands.append(Command.from_dict(cmd.to_dict()))
	return true


## Runs the AI captains for the current tick and submits their commands.
## Returns how many were accepted.
func drive() -> int:
	var state: VoyageState = voyage.get_state()
	if state.ended:
		return 0
	var accepted: int = 0
	for id: int in ai_captain_ids():
		var ai: AICaptain = _captains[id]
		var obs: Observation = Observation.build(state, id, _wreck_memory.get_or_add(id, {}))
		for cmd: Command in ai.think(state.tick, obs):
			if voyage.submit(cmd):
				commands.append(Command.from_dict(cmd.to_dict()))
				accepted += 1
			else:
				refused_ai_commands += 1
	return accepted


## One tick: AI commands first, then the simulation step.
func step() -> void:
	drive()
	voyage.step()


func run_until_end() -> void:
	while not voyage.get_state().ended:
		step()
