class_name Ship
extends RefCounted
## A captain's ship. Position is in tile units (cell centre = cell + 0.5).

enum OrderKind { NONE, SAIL, CLAIM }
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


func cell() -> Vector2i:
	return Vector2i(int(floor(position.x)), int(floor(position.y)))


func is_stopped() -> bool:
	return path.is_empty()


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


func to_dict() -> Dictionary:
	var cargo_out: Array = []
	for item: String in cargo:
		cargo_out.append(item)
	return {
		"id": id, "captain_id": captain_id, "ship_class": ship_class,
		"position": [position.x, position.y], "heading": heading,
		"path": SimDict.cells_to_array(path),
		"order": {"kind": order_kind, "island_id": order_island_id},
		"cargo": cargo_out, "purse": purse,
		"action": {"kind": action_kind, "target_id": action_target_id,
			"progress_ticks": action_progress_ticks, "total_ticks": action_total_ticks,
			"landing": [action_landing.x, action_landing.y],
			"tile": [action_tile.x, action_tile.y]},
	}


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
	var cells: Variant = SimDict.array_to_cells(d.get("path", null))
	if cells == null:
		return null
	var s := Ship.new()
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
	if s.order_kind < OrderKind.NONE or s.order_kind > OrderKind.CLAIM:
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
	return s
