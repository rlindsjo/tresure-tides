class_name Ship
extends RefCounted
## A captain's ship. Position is in tile units (cell centre = cell + 0.5).

## WORK is appended so stored values keep their numbers (M2e).
enum OrderKind { NONE, SAIL, CLAIM, WORK }
## What the ship is busy doing while stopped. One action at a time.
enum ActionKind { NONE, SALVAGE, DIG, CLAIM, BANK, FETCH }

## "No cell" marker for action_landing / action_tile.
const NO_CELL: Vector2i = Vector2i(-1, -1)

## Unique among all ships of a voyage (allocated from VoyageState.ids).
var id: int = 0
var captain_id: int = 0
var ship_class: int = ShipClass.Kind.SLOOP
var position: Vector2 = Vector2.ZERO
var heading: float = 0.0
## Remaining waypoints; path[0] is the next one to reach.
var path: Array[Vector2i] = []
var order_kind: int = OrderKind.NONE
## Island id for a CLAIM order, otherwise -1.
var order_island_id: int = -1
## The plan of a WORK order (site, stop, beach, boat and walk lengths), else null.
var work: WorkPlan = null
## One entry per slot: "wood" or "fish".
var cargo: Array[String] = []
var purse: int = 0
var action_kind: int = ActionKind.NONE
var action_target_id: int = -1
var action_progress_ticks: int = 0
## Ticks the current action needs; 0 while there is no action.
var action_total_ticks: int = 0
## The cell the action works from (the ship's cell when it started).
var action_landing: Vector2i = NO_CELL
## The land tile the boat or crew goes to (crate, wreck or treasure tile);
## NO_CELL for claim, bank and none.
var action_tile: Vector2i = NO_CELL
## Paint coverage 0..PAINT_MAX in multiples of 5; one entry in paint_layers
## (the shooter's captain id, oldest first) per 5 points.
var paint_coverage: int = 0
var paint_layers: Array[int] = []
## Ticks counted toward the next scrub (at sea) or clean (home dock) step.
var scrub_ticks: int = 0
var clean_ticks: int = 0
## Ticks of drench left; 0 = not drenched.
var drenched_ticks: int = 0
## The ship's target: "" none, else "ship" or "merchant" (spec M3 T3).
var target_kind: String = ""
var target_id: int = -1
## Ticks until the next volley; 0 = ready.
var reload_ticks: int = 0
## Consecutive ticks the target has been out of its captain's sight.
var target_unseen_ticks: int = 0
## Aim point shift from the TargetCommand, at most MAX_AIM_OFFSET_TILES long.
var target_aim_offset: Vector2 = Vector2.ZERO


func cell() -> Vector2i:
	return Vector2i(int(floor(position.x)), int(floor(position.y)))


func is_stopped() -> bool:
	return path.is_empty()


## False while drenched (sails down).
func can_fire() -> bool:
	return drenched_ticks <= 0


## True if the ship has no action, or one of the given kinds.
func can_act(own_kinds: Array[int]) -> bool:
	return action_kind == ActionKind.NONE or own_kinds.has(action_kind)


## Counts one more tick of this action (starting it at 0 if it is a different
## one, or the ship is on another cell) and returns the progress so far. A new
## action records `total_ticks`, the ship's cell as landing and `tile`.
func advance_action(kind: int, target_id: int, total_ticks: int, tile: Vector2i = NO_CELL) -> int:
	if action_kind != kind or action_target_id != target_id or action_landing != cell():
		action_kind = kind
		action_target_id = target_id
		action_progress_ticks = 0
		action_total_ticks = total_ticks
		action_landing = cell()
		action_tile = tile
	action_progress_ticks += 1
	return action_progress_ticks


func clear_action() -> void:
	action_kind = ActionKind.NONE
	action_target_id = -1
	action_progress_ticks = 0
	action_total_ticks = 0
	action_landing = NO_CELL
	action_tile = NO_CELL


func clear_order() -> void:
	path.clear()
	order_kind = OrderKind.NONE
	order_island_id = -1
	work = null


func clear_target() -> void:
	target_kind = ""
	target_id = -1
	target_unseen_ticks = 0
	target_aim_offset = Vector2.ZERO


func to_dict() -> Dictionary:
	var cargo_out: Array = []
	for item: String in cargo:
		cargo_out.append(item)
	return {
		"id": id, "captain_id": captain_id, "ship_class": ship_class,
		"position": [position.x, position.y], "heading": heading,
		"path": SimDict.cells_to_array(path),
		"order": _order_dict(),
		"cargo": cargo_out, "purse": purse,
		"action": {"kind": action_kind, "target_id": action_target_id,
			"progress_ticks": action_progress_ticks, "total_ticks": action_total_ticks,
			"landing": [action_landing.x, action_landing.y],
			"tile": [action_tile.x, action_tile.y]},
		"paint": {"coverage": paint_coverage, "layers": paint_layers.duplicate(),
			"scrub_ticks": scrub_ticks, "clean_ticks": clean_ticks,
			"drenched_ticks": drenched_ticks},
		"target": {"kind": target_kind, "id": target_id, "reload_ticks": reload_ticks,
			"unseen_ticks": target_unseen_ticks,
			"aim_offset": [target_aim_offset.x, target_aim_offset.y]},
	}


func _order_dict() -> Dictionary:
	var out: Dictionary = {"kind": order_kind, "island_id": order_island_id}
	if work != null:
		out["work"] = work.to_dict()
	return out


## Returns null on any malformed field.
static func from_dict(d: Dictionary) -> Ship:
	for key: String in ["id", "captain_id", "ship_class", "heading", "purse"]:
		if not SimDict.has_num(d, key):
			return null
	var pos: Variant = d.get("position", null)
	var order: Variant = d.get("order", null)
	var action: Variant = d.get("action", null)
	var cargo_in: Variant = d.get("cargo", null)
	if not CellCodec.is_cell(pos) or not order is Dictionary or not action is Dictionary \
			or not cargo_in is Array:
		return null
	if not SimDict.has_num(order, "kind") or not SimDict.has_num(order, "island_id"):
		return null
	for key: String in ["kind", "target_id", "progress_ticks", "total_ticks"]:
		if not SimDict.has_num(action, key):
			return null
	if not CellCodec.is_cell(action.get("landing", null)) \
			or not CellCodec.is_cell(action.get("tile", null)):
		return null
	var paint: Variant = d.get("paint", null)
	if not paint is Dictionary or not paint.get("layers", null) is Array:
		return null
	for key: String in ["coverage", "scrub_ticks", "clean_ticks", "drenched_ticks"]:
		if not SimDict.has_num(paint, key):
			return null
	var cells: Variant = SimDict.array_to_cells(d.get("path", null))
	if cells == null:
		return null
	var target: Variant = d.get("target", null)
	if not target is Dictionary or not target.get("kind", null) is String \
			or not target.get("aim_offset", null) is Array:
		return null
	for key: String in ["id", "reload_ticks", "unseen_ticks"]:
		if not SimDict.has_num(target, key):
			return null
	var aim: Array = target["aim_offset"]
	if aim.size() != 2 or not SimDict.is_num(aim[0]) or not SimDict.is_num(aim[1]):
		return null
	var aim_offset := Vector2(float(aim[0]), float(aim[1]))
	if not is_finite(aim_offset.x) or not is_finite(aim_offset.y) \
			or aim_offset.length() > SimConstants.MAX_AIM_OFFSET_TILES \
			or not ["", TargetCommand.KIND_SHIP, TargetCommand.KIND_MERCHANT].has(target["kind"]) \
			or int(target["reload_ticks"]) < 0 or int(target["unseen_ticks"]) < 0:
		return null
	var s := Ship.new()
	s.target_kind = target["kind"]
	s.target_id = int(target["id"])
	s.reload_ticks = int(target["reload_ticks"])
	s.target_unseen_ticks = int(target["unseen_ticks"])
	s.target_aim_offset = aim_offset
	s.id = int(d["id"])
	s.captain_id = int(d["captain_id"])
	s.ship_class = int(d["ship_class"])
	if not ShipClass.is_valid(s.ship_class):
		return null
	s.position = Vector2(float(pos[0]), float(pos[1]))
	s.heading = float(d["heading"])
	s.path = cells
	s.order_kind = int(order["kind"])
	s.order_island_id = int(order["island_id"])
	if s.order_kind < OrderKind.NONE or s.order_kind > OrderKind.WORK:
		return null
	if order.has("work"):
		s.work = WorkPlan.from_dict(order["work"])
		if s.work == null:
			return null
	if (s.order_kind == OrderKind.WORK) != (s.work != null):
		return null
	for item: Variant in cargo_in:
		if not item is String or not Cargo.KINDS.has(item):
			return null
		s.cargo.append(item)
	s.purse = int(d["purse"])
	s.action_kind = int(action["kind"])
	if s.action_kind < ActionKind.NONE or s.action_kind > ActionKind.FETCH:
		return null
	s.action_target_id = int(action["target_id"])
	s.action_progress_ticks = int(action["progress_ticks"])
	s.action_total_ticks = int(action["total_ticks"])
	s.action_landing = CellCodec.to_cell(action["landing"])
	s.action_tile = CellCodec.to_cell(action["tile"])
	if s.action_progress_ticks < 0 or s.action_total_ticks < 0:
		return null
	if s.action_kind != ActionKind.NONE and (s.action_progress_ticks > s.action_total_ticks
			or s.action_total_ticks == 0 or s.action_landing == NO_CELL):
		return null
	for c: Vector2i in [s.action_landing, s.action_tile]:
		if c != NO_CELL and (c.x < 0 or c.y < 0):
			return null
	s.paint_coverage = int(paint["coverage"])
	s.scrub_ticks = int(paint["scrub_ticks"])
	s.clean_ticks = int(paint["clean_ticks"])
	s.drenched_ticks = int(paint["drenched_ticks"])
	if s.paint_coverage < 0 or s.paint_coverage > SimConstants.PAINT_MAX \
			or s.paint_coverage % 5 != 0 or s.scrub_ticks < 0 or s.clean_ticks < 0 \
			or s.drenched_ticks < 0 or paint["layers"].size() != s.paint_coverage / 5:
		return null
	for layer: Variant in paint["layers"]:
		if not layer is int and not (layer is float and layer == floorf(layer)):
			return null
		s.paint_layers.append(int(layer))
	return s
