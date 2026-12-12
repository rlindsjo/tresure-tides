class_name M4Voyages
extends RefCounted
## The four M4 replays (spec M4 T6): one per event kind, covering all three modes.
## Each is an AI voyage (three AI captains, idle human slot) recorded with the AI and
## played back without it. The sim seeds were found by `scan` (the first seed from 1
## upward whose normal event plan has the wanted kind and whose run has the wanted
## occurrence), so no event override is needed. Used by tests and tools/record_replay.gd (--m4).

const CAPTAINS: int = 4
const SHIP_CLASSES: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP,
	ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP]

## name -> {mode, kind, map_seed, sim_seed, needs} ("needs": a game event that must occur).
const SCRIPTS: Dictionary = {
	"m4_sprint_fog": {"mode": VoyageMode.SPRINT, "kind": VoyageEvent.KIND_FOG_BANK,
		"map_seed": 85, "sim_seed": 5, "needs": EventSystem.EVENT_STARTED},
	"m4_standard_reveal": {"mode": VoyageMode.STANDARD, "kind": VoyageEvent.KIND_TREASURE_REVEAL,
		"map_seed": 85, "sim_seed": 59, "needs": BottleSystem.EVENT_BOTTLE_COLLECTED},
	"m4_long_tailwind": {"mode": VoyageMode.LONG_HAUL, "kind": VoyageEvent.KIND_TAILWIND,
		"map_seed": 85, "sim_seed": 1, "needs": EventSystem.EVENT_STARTED},
	"m4_standard_serpent": {"mode": VoyageMode.STANDARD, "kind": VoyageEvent.KIND_SERPENT,
		"map_seed": 85, "sim_seed": 4, "needs": SerpentEvent.EVENT_CRATE_SWALLOWED},
}


static func names() -> Array[String]:
	var out: Array[String] = []
	for key: String in SCRIPTS:
		out.append(key)
	out.sort()
	return out


static func map_source(name: String) -> Dictionary:
	return {"generator": Replay.GENERATOR_V1, "seed": SCRIPTS[name]["map_seed"],
		"captain_count": CAPTAINS}


static func duration(name: String) -> float:
	return VoyageMode.seconds(SCRIPTS[name]["mode"])


## The AI voyage for a script entry with an explicit sim seed, run to its end. The
## game event names seen are counted into `seen`.
static func run(name: String, sim_seed: int, seen: Dictionary = {}) -> AiVoyage:
	var av: AiVoyage = AiVoyage.create(Replay.build_map_from(map_source(name)), sim_seed,
		duration(name), SHIP_CLASSES, VoyageSetup.default_setup(CAPTAINS))
	while not av.voyage.get_state().ended:
		av.step()
		for e: GameEvent in av.voyage.drain_events():
			seen[e.type] = int(seen.get(e.type, 0)) + 1
	return av


## The first sim seed from `from_seed` whose event plan has the entry's kind and whose
## run shows the needed game event. -1 if none up to `limit`.
static func scan(name: String, from_seed: int = 1, limit: int = 60) -> int:
	var script: Dictionary = SCRIPTS[name]
	var map: SeaMap = Replay.build_map_from(map_source(name))
	var ticks: int = SimConstants.seconds_to_ticks(duration(name))
	for s: int in range(from_seed, limit + 1):
		var plan: VoyageEvent = EventPlanner.plan(map, s, ticks)
		if plan == null or plan.kind != script["kind"]:
			continue
		var seen: Dictionary = {}
		run(name, s, seen)
		if seen.has(script["needs"]):
			return s
	return -1
