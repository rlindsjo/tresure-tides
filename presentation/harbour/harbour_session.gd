class_name HarbourSession
extends RefCounted
## The loaded save while the game runs: the live HarbourState plus the file it
## came from. `save()` writes the state back with the profile, which only
## commit_voyage changes (voyages_played).
##
## A voyage is plan_voyage (charges nothing), then commit_voyage once it has been
## created, then credit_voyage with its result.

var state: HarbourState

var _store: SaveStore
var _data: Dictionary


## Loads the save in `folder` (a new game if there is none). `now` is whole Unix
## seconds.
static func open(folder: String, now: int) -> HarbourSession:
	var session := HarbourSession.new()
	session._store = SaveStore.new(folder)
	var result: SaveResult = session._store.load(now)
	if not result.ok:
		push_warning("Save could not be loaded (%s); starting from a new game." % result.error)
	session._data = result.data
	session.state = HarbourState.from_dict(session._data["harbour"])
	return session


## What the harbour gives a voyage of `mode` starting at `now`: {bonuses, fed,
## fish (to be paid on commit), crew_cost}. The crew is fed whenever there is
## fish enough. Charges nothing.
func plan_voyage(mode: int, now: int) -> Dictionary:
	state.advance(now)
	var fed: bool = HarbourEffects.can_feed(state, mode)
	var cost: int = HarbourEffects.crew_cost(state, mode)
	return {"bonuses": HarbourEffects.bonuses(state, fed), "fed": fed,
		"fish": cost if fed else 0, "crew_cost": cost}


## Pays for a planned voyage, counts it and saves at once. Returns its serial,
## the new voyages_played.
func commit_voyage(plan: Dictionary) -> int:
	state.add_stock(0, 0, -int(plan["fish"]))
	var serial: int = int(_data["profile"]["voyages_played"]) + 1
	_data["profile"]["voyages_played"] = serial
	save()
	return serial


## Credits the player's share of a finished voyage and saves. Returns {gold,
## wood, fish (what the stock really gained), saved}, or {} if nothing was
## credited (serial already used, or no player row).
func credit_voyage(result: VoyageResult, serial: int, now: int) -> Dictionary:
	state.advance(now)
	var gold: int = state.gold
	var wood: int = state.wood
	var fish: int = state.fish
	if HarbourRules.credit_voyage(state, result, serial, now) != HarbourRules.OK:
		return {}
	var gained: Dictionary = {"gold": state.gold - gold, "wood": state.wood - wood,
		"fish": state.fish - fish}
	gained["saved"] = save() == "ok"
	return gained


## Returns SaveStore.save's answer: "ok" or an error string.
func save() -> String:
	_data["harbour"] = state.to_dict()
	var outcome: String = _store.save(_data)
	if outcome != "ok":
		push_warning("Save failed: %s" % outcome)
	return outcome
