class_name VoyageEvent
extends RefCounted
## The one planned event of a voyage (spec M4 T4): kind, window, own seed, phase and
## typed params. Saved and hashed in VoyageState. Params are typed per kind and
## from_dict converts every key explicitly, because JSON turns all numbers into floats
## and the state hash tells 1 from 1.0.

const KIND_FOG_BANK: String = "fog_bank"
const KIND_TREASURE_REVEAL: String = "treasure_reveal"
const KIND_TAILWIND: String = "tailwind"
const KIND_SERPENT: String = "serpent"
const PHASE_PLANNED: String = "planned"
const PHASE_ACTIVE: String = "active"
const PHASE_DONE: String = "done"

var kind: String = ""
var start_tick: int = 0
## Exclusive. start_tick + 1 for the instant reveal.
var end_tick: int = 0
var seed: int = 0
var phase: String = PHASE_PLANNED
## fog_bank: cell (Vector2i) and radius (float); treasure_reveal: empty;
## tailwind: lanes (Array of {from: Vector2i, to: Vector2i});
## serpent: start (Vector2i), pos (Vector2), waypoint (Vector2i), cooldown_until (int).
var params: Dictionary = {}


## The event length in ticks a kind must have, or -1 for an unknown kind.
static func length_of(event_kind: String) -> int:
	match event_kind:
		KIND_FOG_BANK:
			return SimConstants.FOG_BANK_TICKS
		KIND_TREASURE_REVEAL:
			return 1
		KIND_TAILWIND:
			return SimConstants.LANE_TICKS
		KIND_SERPENT:
			return SimConstants.SERPENT_TICKS
	return -1


func is_active() -> bool:
	return phase == PHASE_ACTIVE


## Params as plain JSON-safe data (cells as [x, y]); also the public event payload.
func params_to_dict() -> Dictionary:
	if kind == KIND_FOG_BANK:
		var cell: Vector2i = params["cell"]
		return {"cell": [cell.x, cell.y], "radius": float(params["radius"])}
	if kind == KIND_TAILWIND:
		var lanes: Array = []
		for lane: Dictionary in params["lanes"]:
			var a: Vector2i = lane["from"]
			var b: Vector2i = lane["to"]
			lanes.append({"from": [a.x, a.y], "to": [b.x, b.y]})
		return {"lanes": lanes}
	if kind == KIND_SERPENT:
		var start: Vector2i = params["start"]
		var pos: Vector2 = params["pos"]
		var waypoint: Vector2i = params["waypoint"]
		return {"start": [start.x, start.y], "pos": [float(pos.x), float(pos.y)],
			"waypoint": [waypoint.x, waypoint.y], "cooldown_until": int(params["cooldown_until"])}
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
	elif e.kind == KIND_TAILWIND:
		var lanes: Variant = _lanes_from(p)
		if lanes == null:
			return null
		e.params = {"lanes": lanes}
	elif e.kind == KIND_SERPENT:
		var serpent: Variant = _serpent_from(p)
		if serpent == null:
			return null
		e.params = serpent
	elif not p.is_empty():
		return null
	return e


## Typed lanes, or null: 1 to LANE_COUNT lanes, each {from, to} cells with from != to.
## Cells on the map are checked by VoyageState.from_dict.
static func _lanes_from(p: Dictionary) -> Variant:
	if p.size() != 1 or not p.get("lanes", null) is Array:
		return null
	var raw: Array = p["lanes"]
	if raw.is_empty() or raw.size() > SimConstants.LANE_COUNT:
		return null
	var out: Array = []
	for lane: Variant in raw:
		if not lane is Dictionary or lane.size() != 2 \
				or not CellCodec.is_cell(lane.get("from", null)) \
				or not CellCodec.is_cell(lane.get("to", null)):
			return null
		var a: Vector2i = CellCodec.to_cell(lane["from"])
		var b: Vector2i = CellCodec.to_cell(lane["to"])
		if a == b:
			return null
		out.append({"from": a, "to": b})
	return out


## Typed serpent params, or null (pos must be finite, cooldown_until >= 0).
static func _serpent_from(p: Dictionary) -> Variant:
	if p.size() != 4 or not CellCodec.is_cell(p.get("start", null)) \
			or not CellCodec.is_cell(p.get("waypoint", null)) \
			or not SimDict.has_num(p, "cooldown_until"):
		return null
	var pos: Variant = SimDict.to_vec2(p.get("pos", null))
	if pos == null or int(p["cooldown_until"]) < 0:
		return null
	return {"start": CellCodec.to_cell(p["start"]), "pos": pos,
		"waypoint": CellCodec.to_cell(p["waypoint"]), "cooldown_until": int(p["cooldown_until"])}
