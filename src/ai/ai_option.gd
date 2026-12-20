class_name AiOption
extends RefCounted
## One thing a ship can do: where it goes and why. Compared by kind and target.
## Kind values double as the tie-break order (lower first); the T8 combat kinds
## (RAID_MERCHANT to GRAB_DROPPED) come after BANK and must stay last
## (is_combat). BUY_SHIP (M3-T19: sail to a held harbour dock to buy a ship)
## sits before them, and BOTTLE (M4-T7: a trailing captain sails to a bottle
## in sight) after it.

enum Kind { IDLE, CRATE, WRECK, TREASURE, CLAIM_ISLAND, BANK, EXPLORE, BUY_SHIP,
	BOTTLE, RAID_MERCHANT, CHASE_RIVAL, GUARD_PORT, GRAB_DROPPED }

var kind: int = Kind.IDLE
## Crate, wreck, treasure, island, merchant, rival ship or dropped crate id; -1
## for IDLE and BANK (GUARD_PORT: the rival it shoots at; BUY_SHIP: the harbour island).
var target_id: int = -1
## Where the ship sails to.
var cell: Vector2i = Vector2i.ZERO
var ship_id: int = -1
## "wreck", "crate" or "treasure" when this option is ordered with a WorkSiteCommand
## (M2e: `cell` is then the planned stop, only used for scoring); "" for the rest
## (fish are taken by sailing over them).
var work_kind: String = ""
## Score and its parts, for tests and tuning.
var score: float = 0.0
var value: float = 0.0
var cost: float = 0.0
var risk: float = 0.0
## Combat options: the TargetCommand to send ("" for none), where the target
## was seen, the port a GUARD_PORT option protects, and the path length (tiles).
var aim_kind: String = ""
var aim_id: int = -1
var aim_position: Vector2 = Vector2.ZERO
var port_key: String = ""
var distance: int = 0


static func make(kind_in: int, cell_in: Vector2i, target_id_in: int = -1,
		ship_id_in: int = -1) -> AiOption:
	var o := AiOption.new()
	o.kind = kind_in
	o.cell = cell_in
	o.target_id = target_id_in
	o.ship_id = ship_id_in
	return o


## Same decision (kind, target, cell); score and ship do not matter. Work options
## compare by site only: their planned stop moves with the ship (M2e).
func same_as(other: AiOption) -> bool:
	if other == null or kind != other.kind or target_id != other.target_id:
		return false
	if work_kind != "" or other.work_kind != "":
		return work_kind == other.work_kind
	return cell == other.cell


## True for the T8 options (raid, chase, guard, grab).
func is_combat() -> bool:
	return kind >= Kind.RAID_MERCHANT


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
		Kind.RAID_MERCHANT:
			return "merchant:" + str(target_id)
		Kind.CHASE_RIVAL:
			return "rival:" + str(target_id)
		Kind.GUARD_PORT:
			return "guard:" + port_key
		Kind.GRAB_DROPPED:
			return "dropped:" + str(target_id)
		Kind.EXPLORE:
			return "explore:%d,%d" % [cell.x, cell.y]
		Kind.BUY_SHIP:
			return "buy"  # one buyer per captain at a time
		Kind.BOTTLE:
			return "bottle:" + str(target_id)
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
