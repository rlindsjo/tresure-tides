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
## Sorted by ship id (a captain may have several).
var ships: Array[Ship] = []
## Sorted by id (the crate point's index).
var crates: Array[Crate] = []
## Sorted by id; emptied wrecks are removed.
var wrecks: Array[Wreck] = []
## Sorted by id; dug spots stay, marked dug.
var treasure: Array[TreasureSpot] = []
## Sorted by island id; harbour islands only.
var claims: Array[IslandClaim] = []
## Paint balls in flight, sorted by id.
var balls: Array[PaintBall] = []
## Dropped crates, sorted by id.
var dropped: Array[DroppedCrate] = []
## Own counters for balls and dropped crates (not `ids`, so ship ids never shift).
var next_ball_id: int = 1
var next_drop_id: int = 1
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


## The ship with this ship id, or null.
func get_ship(ship_id: int) -> Ship:
	for s: Ship in ships:
		if s.id == ship_id:
			return s
	return null


## All ships of a captain, sorted by ship id.
func ships_of(captain_id: int) -> Array[Ship]:
	var out: Array[Ship] = []
	for s: Ship in ships:
		if s.captain_id == captain_id:
			out.append(s)
	return out


## The captain's lowest-id ship, or null. For one-ship code paths; prefer ships_of.
func first_ship_of(captain_id: int) -> Ship:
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
	var ball_out: Array = []
	for b: PaintBall in balls:
		ball_out.append(b.to_dict())
	var dropped_out: Array = []
	for c: DroppedCrate in dropped:
		dropped_out.append(c.to_dict())
	return {
		"balls": ball_out, "dropped": dropped_out,
		"next_ball_id": next_ball_id, "next_drop_id": next_drop_id,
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
	if not _fleet_is_valid(s):
		return null
	if not _load_loot(s, d):
		return null
	if not _load_combat(s, d):
		return null
	for cmd_d: Variant in d["pending"]:
		var cmd: Command = Command.from_dict(cmd_d) if cmd_d is Dictionary else null
		if cmd == null:
			return null
		s.pending.append(cmd)
	return s


## Captain ids and ship ids are positive and strictly increase, no ship id is a
## captain id, every ship has a
## known captain, every captain has 1..FleetRules.MAX_SHIPS ships and every id
## is below ids.next_id().
static func _fleet_is_valid(s: VoyageState) -> bool:
	var last: int = 0
	for c: Captain in s.captains:
		if c.id <= last or c.id >= s.ids.next_id():
			return false
		last = c.id
	last = 0
	for ship: Ship in s.ships:
		if ship.id <= last or ship.id >= s.ids.next_id() \
				or s.get_captain(ship.id) != null or s.get_captain(ship.captain_id) == null:
			return false
		last = ship.id
	for c: Captain in s.captains:
		var n: int = s.ships_of(c.id).size()
		if n < 1 or n > FleetRules.MAX_SHIPS:
			return false
	return true


## Parses balls and dropped crates into `s`. Missing keys mean "none yet" (older
## dictionaries); present ones must be well formed, with strictly increasing ids
## below their counter. False otherwise.
static func _load_combat(s: VoyageState, d: Dictionary) -> bool:
	for key: String in ["next_ball_id", "next_drop_id"]:
		if d.has(key) and not (SimDict.is_num(d[key]) and int(d[key]) >= 1):
			return false
	for key: String in ["balls", "dropped"]:
		if d.has(key) and not d[key] is Array:
			return false
	s.next_ball_id = int(d.get("next_ball_id", 1))
	s.next_drop_id = int(d.get("next_drop_id", 1))
	var last: int = 0
	for v: Variant in d.get("balls", []):
		var b: PaintBall = PaintBall.from_dict(v) if v is Dictionary else null
		if b == null or b.id <= last or b.id >= s.next_ball_id:
			return false
		last = b.id
		s.balls.append(b)
	last = 0
	for v: Variant in d.get("dropped", []):
		var c: DroppedCrate = DroppedCrate.from_dict(v) if v is Dictionary else null
		if c == null or c.id <= last or c.id >= s.next_drop_id:
			return false
		last = c.id
		s.dropped.append(c)
	return true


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
