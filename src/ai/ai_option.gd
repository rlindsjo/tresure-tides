class_name AiOption
extends RefCounted
## One thing a ship can do: where it goes and why. Compared by kind and target.

enum Kind { IDLE, COLLECT, HOME }

var kind: int = Kind.IDLE
## What COLLECT goes for: "crate" or "wreck" (else "") and its id.
var target_kind: String = ""
var target_id: int = -1
## Where the ship sails to.
var cell: Vector2i = Vector2i.ZERO


static func make(kind_in: int, cell_in: Vector2i, target_kind_in: String = "",
		target_id_in: int = -1) -> AiOption:
	var o := AiOption.new()
	o.kind = kind_in
	o.cell = cell_in
	o.target_kind = target_kind_in
	o.target_id = target_id_in
	return o


func same_as(other: AiOption) -> bool:
	return other != null and kind == other.kind and target_kind == other.target_kind \
			and target_id == other.target_id and cell == other.cell


## "kind:id" for COLLECT targets, so ships of one captain do not pick the same one.
func target_key() -> String:
	if target_kind == "":
		return ""
	return target_kind + ":" + str(target_id)
