class_name AiOption
extends RefCounted
## One thing a ship can do: where it goes and why. Compared by kind and target.
## Kind values double as the tie-break order (lower first); T8 adds more kinds
## after BANK.

enum Kind { IDLE, CRATE, WRECK, TREASURE, CLAIM_ISLAND, BANK }

var kind: int = Kind.IDLE
## Crate id, wreck id, treasure id or island id; -1 for IDLE and BANK.
var target_id: int = -1
## Where the ship sails to.
var cell: Vector2i = Vector2i.ZERO
var ship_id: int = -1
## Score and its parts, for tests and tuning.
var score: float = 0.0
var value: float = 0.0
var cost: float = 0.0
var risk: float = 0.0


static func make(kind_in: int, cell_in: Vector2i, target_id_in: int = -1,
		ship_id_in: int = -1) -> AiOption:
	var o := AiOption.new()
	o.kind = kind_in
	o.cell = cell_in
	o.target_id = target_id_in
	o.ship_id = ship_id_in
	return o


## Same decision (kind, target, cell); score and ship do not matter.
func same_as(other: AiOption) -> bool:
	return other != null and kind == other.kind and target_id == other.target_id \
			and cell == other.cell


## True for options that go for a thing out at sea or on an island.
func has_target() -> bool:
	return kind != Kind.IDLE and kind != Kind.BANK


## "name:id" for targeted options, so ships of one captain do not pick the same one.
func target_key() -> String:
	match kind:
		Kind.CRATE:
			return "crate:" + str(target_id)
		Kind.WRECK:
			return "wreck:" + str(target_id)
		Kind.TREASURE:
			return "treasure:" + str(target_id)
		Kind.CLAIM_ISLAND:
			return "island:" + str(target_id)
	return ""


## True if `a` beats `b`: higher score, then lower kind, target id, ship id.
static func better(a: AiOption, b: AiOption) -> bool:
	if b == null:
		return true
	if absf(a.score - b.score) > 1e-9:
		return a.score > b.score
	if a.kind != b.kind:
		return a.kind < b.kind
	if a.target_id != b.target_id:
		return a.target_id < b.target_id
	return a.ship_id < b.ship_id
