class_name VoyageState
extends RefCounted
## Everything that defines a voyage at one moment. Fully serialisable.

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
## Sorted by id (the crate point's index).
var crates: Array[Crate] = []
## Sorted by id; emptied wrecks are removed.
var wrecks: Array[Wreck] = []
## Sorted by id; dug spots stay, marked dug.
var treasure: Array[TreasureSpot] = []
## Sorted by island id; harbour islands only.
var claims: Array[IslandClaim] = []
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


func get_wreck(wreck_id: int) -> Wreck:
	for w: Wreck in wrecks:
		if w.id == wreck_id:
			return w
	return null


func get_treasure(spot_id: int) -> TreasureSpot:
	for t: TreasureSpot in treasure:
		if t.id == spot_id:
			return t
	return null


func get_claim(island_id: int) -> IslandClaim:
	for c: IslandClaim in claims:
		if c.island_id == island_id:
			return c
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
	var crate_out: Array = []
	for c: Crate in crates:
		crate_out.append(c.to_dict())
	var wreck_out: Array = []
	for w: Wreck in wrecks:
		wreck_out.append(w.to_dict())
	var treasure_out: Array = []
	for t: TreasureSpot in treasure:
		treasure_out.append(t.to_dict())
	var claim_out: Array = []
	for c: IslandClaim in claims:
		claim_out.append(c.to_dict())
	return {
		"crates": crate_out, "wrecks": wreck_out, "treasure": treasure_out, "claims": claim_out,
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
	for key: String in ["captains", "ships", "pending", "crates", "wrecks", "treasure", "claims"]:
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
	if not _load_loot(s, d):
		return null
	for cmd_d: Variant in d["pending"]:
		var cmd: Command = Command.from_dict(cmd_d) if cmd_d is Dictionary else null
		if cmd == null:
			return null
		s.pending.append(cmd)
	return s


## Parses crates, wrecks, treasure and claims into `s`. False if any entry is
## malformed, out of order (ids must strictly increase) or off the map.
static func _load_loot(s: VoyageState, d: Dictionary) -> bool:
	var last: int = -1
	for v: Variant in d["crates"]:
		var c: Crate = Crate.from_dict(v) if v is Dictionary else null
		if c == null or c.id <= last or not s.map.in_bounds(c.tile):
			return false
		last = c.id
		s.crates.append(c)
	last = -1
	for v: Variant in d["wrecks"]:
		var w: Wreck = Wreck.from_dict(v) if v is Dictionary else null
		if w == null or w.id <= last or not s.map.in_bounds(w.tile):
			return false
		last = w.id
		s.wrecks.append(w)
	last = -1
	for v: Variant in d["treasure"]:
		var t: TreasureSpot = TreasureSpot.from_dict(v) if v is Dictionary else null
		if t == null or t.id <= last or not s.map.in_bounds(t.tile) \
				or not s.map.in_bounds(t.access):
			return false
		last = t.id
		s.treasure.append(t)
	last = -1
	for v: Variant in d["claims"]:
		var c: IslandClaim = IslandClaim.from_dict(v) if v is Dictionary else null
		if c == null or c.island_id <= last:
			return false
		var island: IslandSite = s.map.get_island(c.island_id)
		if island == null or not island.harbour:
			return false
		if c.owner != -1 and s.get_captain(c.owner) == null:
			return false
		last = c.island_id
		s.claims.append(c)
	return true
