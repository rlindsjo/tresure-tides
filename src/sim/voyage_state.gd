class_name VoyageState
extends RefCounted
## Everything that defines a voyage at one moment. Fully serialisable.
## T6 adds crates, wrecks, treasure and claims lists here (and to to_dict).

## Number of ticks already run. Commands with this tick apply on the next step.
var tick: int = 0
var duration_ticks: int = 0
var map: SeaMap = null
var rng: SeededRandom = SeededRandom.new()
var ids: IdAllocator = IdAllocator.new()
## Sorted by id.
var captains: Array[Captain] = []
## Sorted by captain id (one ship per captain).
var ships: Array[Ship] = []
## Submitted commands not yet applied, in submission order.
var pending: Array[Command] = []
var ended: bool = false


func get_captain(captain_id: int) -> Captain:
	for c: Captain in captains:
		if c.id == captain_id:
			return c
	return null


## Captain ids are allocated from the id allocator and are NOT slots.
func captain_for_slot(slot: int) -> Captain:
	for c: Captain in captains:
		if c.slot == slot:
			return c
	return null


func get_ship(captain_id: int) -> Ship:
	for s: Ship in ships:
		if s.captain_id == captain_id:
			return s
	return null


func to_dict() -> Dictionary:
	var caps: Array = []
	for c: Captain in captains:
		caps.append(c.to_dict())
	var shp: Array = []
	for s: Ship in ships:
		shp.append(s.to_dict())
	var pend: Array = []
	for cmd: Command in pending:
		pend.append(cmd.to_dict())
	return {
		"tick": tick, "duration_ticks": duration_ticks, "map": map.to_dict(),
		"rng": rng.to_dict(), "ids": ids.to_dict(), "captains": caps, "ships": shp,
		"pending": pend, "ended": ended,
	}


## Returns null on any malformed part.
static func from_dict(d: Dictionary) -> VoyageState:
	for key: String in ["tick", "duration_ticks"]:
		if not SimDict.has_num(d, key):
			return null
	for key: String in ["map", "rng", "ids"]:
		if not d.get(key, null) is Dictionary:
			return null
	for key: String in ["captains", "ships", "pending"]:
		if not d.get(key, null) is Array:
			return null
	if not d.get("ended", null) is bool:
		return null
	var s := VoyageState.new()
	s.tick = int(d["tick"])
	s.duration_ticks = int(d["duration_ticks"])
	s.ended = d["ended"]
	s.map = SeaMap.from_dict(d["map"])
	s.rng = SeededRandom.from_dict(d["rng"])
	if s.map == null or s.rng == null:
		return null
	s.ids = IdAllocator.from_dict(d["ids"])
	for cd: Variant in d["captains"]:
		var c: Captain = Captain.from_dict(cd) if cd is Dictionary else null
		if c == null or c.fog.size() != s.map.width * s.map.height:
			return null
		s.captains.append(c)
	for sd: Variant in d["ships"]:
		var ship: Ship = Ship.from_dict(sd) if sd is Dictionary else null
		if ship == null:
			return null
		s.ships.append(ship)
	if s.ships.size() != s.captains.size():
		return null
	for i: int in s.captains.size():
		if s.ships[i].captain_id != s.captains[i].id:
			return null
		if i > 0 and s.captains[i].id <= s.captains[i - 1].id:
			return null
	for cmd_d: Variant in d["pending"]:
		var cmd: Command = Command.from_dict(cmd_d) if cmd_d is Dictionary else null
		if cmd == null:
			return null
		s.pending.append(cmd)
	return s
