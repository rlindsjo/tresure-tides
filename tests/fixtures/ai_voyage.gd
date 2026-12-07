class_name AiVoyageScript
extends RefCounted
## The M3 AI voyage: three AI captains (Trader, Bully, Turtle at Normal) and one
## human slot that gives no orders, on a generated map, 10 minutes. `record`
## runs it with the AI and returns every command it issued; the replay then
## plays them back with Voyage alone. Shared by tests and
## tools/record_replay.gd (--ai).

const MAP_SEED: int = 85
const SIM_SEED: int = 5
const CAPTAINS: int = 4
const DURATION_SECONDS: float = 600.0
const SHIP_CLASSES: Array[int] = [ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP,
	ShipClass.Kind.SLOOP, ShipClass.Kind.SLOOP]


static func map_source() -> Dictionary:
	return {"generator": Replay.GENERATOR_V1, "seed": MAP_SEED, "captain_count": CAPTAINS}


static func setup() -> Array[Dictionary]:
	return VoyageSetup.default_setup(CAPTAINS)


## The AI voyage, run to its end.
static func run() -> AiVoyage:
	var av: AiVoyage = AiVoyage.create(Replay.build_map_from(map_source()), SIM_SEED,
			DURATION_SECONDS, SHIP_CLASSES, setup())
	av.run_until_end()
	return av
