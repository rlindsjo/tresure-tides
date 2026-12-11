class_name Merchant
extends RefCounted
## A trading ship (spec M3 T4). It sails from a map edge to a port, sells its
## cargo there and leaves. Merchants never block ships.

enum Mode { SAILING, TRADING, FLEEING, LEAVING }
## TRADER sails to a port and sells; PASSER sails to a far edge and leaves unpaid.
enum Role { TRADER, PASSER }

## From VoyageState.next_merchant_id (not the shared id allocator).
var id: int = 0
var position: Vector2 = Vector2.ZERO
## "wood" or "fish".
var cargo: Array[String] = []
## Remaining waypoints (cell centres), the dotted route.
var path: Array[Vector2i] = []
## The port it sails to ("" while leaving), see Ports.
var port_key: String = ""
## Paint hits taken, 0..MERCHANT_MAX_HITS (T5).
var hits: int = 0
var mode: int = Mode.SAILING
var role: int = Role.TRADER
## Cargo count at spawn; the drench bounty is a percentage of it.
var starting_cargo: int = 0
## Ticks of trading left while TRADING.
var trade_ticks: int = 0
## Captain ids that hit this merchant (T5), sorted, no duplicates.
var raiders: Array[int] = []


func cell() -> Vector2i:
	return Vector2i(floori(position.x), floori(position.y))


## FLEEING and LEAVING merchants cannot be hit or targeted.
func is_untouchable() -> bool:
	return mode == Mode.FLEEING or mode == Mode.LEAVING


func to_dict() -> Dictionary:
	return {
		"id": id, "position": [position.x, position.y], "cargo": cargo.duplicate(),
		"path": SimDict.cells_to_array(path), "port_key": port_key, "hits": hits,
		"mode": mode, "role": role, "starting_cargo": starting_cargo, "trade_ticks": trade_ticks, "raiders": raiders.duplicate(),
	}


## Returns null on any malformed or out-of-range field.
static func from_dict(d: Dictionary) -> Merchant:
	for key: String in ["id", "hits", "mode", "trade_ticks", "role", "starting_cargo"]:
		if not SimDict.has_num(d, key):
			return null
	var pos: Variant = SimDict.to_vec2(d.get("position", null))
	var cells: Variant = SimDict.array_to_cells(d.get("path", null))
	var cargo_in: Variant = d.get("cargo", null)
	var raiders_in: Variant = d.get("raiders", null)
	if pos == null or cells == null or not d.get("port_key", null) is String \
			or not cargo_in is Array or not raiders_in is Array:
		return null
	var m := Merchant.new()
	m.id = int(d["id"])
	m.position = pos
	m.path = cells
	m.port_key = d["port_key"]
	m.hits = int(d["hits"])
	m.mode = int(d["mode"])
	m.trade_ticks = int(d["trade_ticks"])
	m.role = int(d["role"])
	m.starting_cargo = int(d["starting_cargo"])
	if m.role < Role.TRADER or m.role > Role.PASSER or m.starting_cargo < 0 \
			or m.starting_cargo > SimConstants.MERCHANT_CARGO_MAX:
		return null
	if m.id < 1 or m.hits < 0 or m.hits > SimConstants.MERCHANT_MAX_HITS \
			or m.mode < Mode.SAILING or m.mode > Mode.LEAVING or m.trade_ticks < 0 \
			or cargo_in.size() > SimConstants.MERCHANT_CARGO_MAX:
		return null
	for item: Variant in cargo_in:
		if not item is String or not Cargo.KINDS.has(item):
			return null
		m.cargo.append(item)
	var last: int = -1
	for r: Variant in raiders_in:
		if not SimDict.is_num(r) or int(r) <= last:
			return null
		last = int(r)
		m.raiders.append(last)
	return m
