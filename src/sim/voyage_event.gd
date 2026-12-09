class_name VoyageEvent
extends RefCounted
## The one planned event of a voyage (spec M4 T4): kind, window, own seed, phase and
## typed params. Saved and hashed in VoyageState. Params are typed per kind and
## from_dict converts every key explicitly, because JSON turns all numbers into floats
## and the state hash tells 1 from 1.0.

const KIND_FOG_BANK: String = "fog_bank"
const KIND_TREASURE_REVEAL: String = "treasure_reveal"
const PHASE_PLANNED: String = "planned"
const PHASE_ACTIVE: String = "active"
const PHASE_DONE: String = "done"

var kind: String = ""
var start_tick: int = 0
## Exclusive. start_tick + 1 for the instant reveal.
var end_tick: int = 0
var seed: int = 0
var phase: String = PHASE_PLANNED
## fog_bank: cell (Vector2i) and radius (float); treasure_reveal: empty.
var params: Dictionary = {}


## The event length in ticks a kind must have, or -1 for an unknown kind.
static func length_of(event_kind: String) -> int:
	match event_kind:
		KIND_FOG_BANK:
			return SimConstants.FOG_BANK_TICKS
		KIND_TREASURE_REVEAL:
			return 1
	return -1


func is_active() -> bool:
	return phase == PHASE_ACTIVE


## Params as plain JSON-safe data (cells as [x, y]); also the public event payload.
func params_to_dict() -> Dictionary:
	if kind == KIND_FOG_BANK:
		var cell: Vector2i = params["cell"]
		return {"cell": [cell.x, cell.y], "radius": float(params["radius"])}
	return {}


func to_dict() -> Dictionary:
	return {"kind": kind, "start_tick": start_tick, "end_tick": end_tick, "seed": seed,
		"phase": phase, "params": params_to_dict()}


## Returns null on any malformed or out-of-range field. The start tick inside the
## voyage and cells on the map are checked by VoyageState.from_dict.
static func from_dict(d: Dictionary) -> VoyageEvent:
	for key: String in ["start_tick", "end_tick", "seed"]:
		if not SimDict.has_num(d, key):
			return null
	if not (d.get("kind", null) is String and d.get("phase", null) is String
			and d.get("params", null) is Dictionary):
		return null
	var e := VoyageEvent.new()
	e.kind = d["kind"]
	e.phase = d["phase"]
	e.start_tick = int(d["start_tick"])
	e.end_tick = int(d["end_tick"])
	e.seed = int(d["seed"])
	if not [PHASE_PLANNED, PHASE_ACTIVE, PHASE_DONE].has(e.phase):
		return null
	var length: int = length_of(e.kind)
	if length < 0 or e.start_tick < 0 or e.end_tick <= e.start_tick \
			or e.end_tick != e.start_tick + length or e.seed < 0:
		return null
	var p: Dictionary = d["params"]
	if e.kind == KIND_FOG_BANK:
		if p.size() != 2 or not CellCodec.is_cell(p.get("cell", null)) \
				or not SimDict.has_num(p, "radius") \
				or float(p["radius"]) != SimConstants.FOG_BANK_RADIUS_TILES:
			return null
		e.params = {"cell": CellCodec.to_cell(p["cell"]), "radius": float(p["radius"])}
	elif not p.is_empty():
		return null
	return e
