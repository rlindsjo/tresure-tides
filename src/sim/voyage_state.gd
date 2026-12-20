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
## Sorted by id; dug spots stay, marked dug until they respawn.
var treasure: Array[TreasureSpot] = []
## Respawn delays of dug treasure (BAL-4); own stream.
var treasure_rng: SeededRandom = SeededRandom.new()
## Sorted by island id; harbour islands only.
var claims: Array[IslandClaim] = []
## Paint balls in flight, sorted by id.
var balls: Array[PaintBall] = []
## Dropped crates, sorted by id.
var dropped: Array[DroppedCrate] = []
## Own counters for balls and dropped crates (not `ids`, so ship ids never shift).
var next_ball_id: int = 1
var next_drop_id: int = 1
## Merchants, sorted by id; own counter (not `ids`), and the tick the next one is due.
var merchants: Array[Merchant] = []
var next_merchant_id: int = 1
var next_merchant_tick: int = 0
## Port key (see Ports) -> safety 0..PORT_SAFETY_MAX.
var port_safety: Dictionary = {}
## Port key -> tick of the last raid penalty that hit it (M3 T5). A port recovers
## only when no penalty hit it in the last PORT_RECOVER_TICKS.
var port_last_raid_tick: Dictionary = {}
## Message-in-a-bottle pickups (M4 T3), sorted by id; own counter and due tick; own
## random stream so merchant timing and every other stream stay as they were.
var bottles: Array[Bottle] = []
var next_bottle_id: int = 1
var next_bottle_tick: int = 0
var bottle_rng: SeededRandom = SeededRandom.new()
## The one planned event of the voyage (M4 T4), or null.
var event: VoyageEvent = null
## Captain ids, sorted. `leaders` get the gold glint; `trailing` are the catch-up
## recipients (see CatchUp).
var leaders: Array[int] = []
var trailing: Array[int] = []
## The player's harbour bonuses (VoyageBonuses; captain slot 0 only). Empty or all
## default means none. Serialised only when not default, so voyages without
## bonuses hash exactly as before M5.
var bonuses: Dictionary = {}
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


func get_crate(crate_id: int) -> Crate:
	for c: Crate in crates:
		if c.id == crate_id:
			return c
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
	var merchant_out: Array = []
	for m: Merchant in merchants:
		merchant_out.append(m.to_dict())
	var bottle_out: Array = []
	for b: Bottle in bottles:
		bottle_out.append(b.to_dict())
	var out: Dictionary = {
		"event": event.to_dict() if event != null else null,
		"bottles": bottle_out, "next_bottle_id": next_bottle_id,
		"next_bottle_tick": next_bottle_tick, "bottle_rng": bottle_rng.to_dict(),
		"leaders": leaders.duplicate(), "trailing": trailing.duplicate(),
		"merchants": merchant_out, "next_merchant_id": next_merchant_id,
		"next_merchant_tick": next_merchant_tick, "port_safety": port_safety.duplicate(),
		"port_last_raid_tick": port_last_raid_tick.duplicate(),
		"balls": ball_out, "dropped": dropped_out,
		"next_ball_id": next_ball_id, "next_drop_id": next_drop_id,
		"crates": crate_out, "wrecks": wreck_out, "treasure": treasure_out, "claims": claim_out,
		"treasure_rng": treasure_rng.to_dict(),
		"tick": tick, "duration_ticks": duration_ticks, "map": map.to_dict(),
		"rng": rng.to_dict(), "ids": ids.to_dict(), "captains": caps, "ships": shp,
		"pending": pend, "ended": ended,
	}
	if not VoyageBonuses.is_default(bonuses):
		out["bonuses"] = bonuses.duplicate(true)
	return out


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
	if not _load_trade(s, d):
		return null
	if not _load_catchup(s, d):
		return null
	if not _load_event(s, d):
		return null
	if d.has("bonuses"):
		# Optional (absent means none); when present it must be a full valid set.
		var b: Variant = null
		if d["bonuses"] is Dictionary and not (d["bonuses"] as Dictionary).is_empty():
			b = VoyageBonuses.normalised(d["bonuses"])
		if b == null:
			return null
		s.bonuses = b
	for cmd_d: Variant in d["pending"]:
		var cmd: Command = Command.from_dict(cmd_d) if cmd_d is Dictionary else null
		if cmd == null:
			return null
		s.pending.append(cmd)
	return s


## Captain ids and ship ids are positive and strictly increase, no ship id is a
## captain id, every ship has a
## known captain, every captain has 1..FleetRules.MAX_SHIPS ships and every id
## is below ids.next_id(). A ship's work plan has its stop and beach on the map.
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
		if ship.work != null and (not s.map.in_bounds(ship.work.stop)
				or not s.map.in_bounds(ship.work.beach)):
			return false
	for c: Captain in s.captains:
		var n: int = s.ships_of(c.id).size()
		if n < 1 or n > FleetRules.MAX_SHIPS:
			return false
	return true


## Parses bottles, their counter, due tick and stream, and the leader and trailing
## lists. All keys are required; bottle ids strictly increase below the counter,
## tiles lie on the map, and the lists hold sorted unique known captain ids.
static func _load_catchup(s: VoyageState, d: Dictionary) -> bool:
	if not (SimDict.has_num(d, "next_bottle_id") and int(d["next_bottle_id"]) >= 1
			and SimDict.has_num(d, "next_bottle_tick") and int(d["next_bottle_tick"]) >= 0):
		return false
	for key: String in ["bottles", "leaders", "trailing"]:
		if not d.get(key, null) is Array:
			return false
	if not d.get("bottle_rng", null) is Dictionary:
		return false
	var rng: SeededRandom = SeededRandom.from_dict(d["bottle_rng"])
	if rng == null:
		return false
	s.bottle_rng = rng
	s.next_bottle_id = int(d["next_bottle_id"])
	s.next_bottle_tick = int(d["next_bottle_tick"])
	var last: int = 0
	for v: Variant in d["bottles"]:
		var b: Bottle = Bottle.from_dict(v) if v is Dictionary else null
		if b == null or b.id <= last or b.id >= s.next_bottle_id or not s.map.in_bounds(b.tile) \
				or (b.for_captain_id != -1 and s.get_captain(b.for_captain_id) == null):
			return false
		last = b.id
		s.bottles.append(b)
	for key: String in ["leaders", "trailing"]:
		var out: Array[int] = []
		var prev: int = 0
		for v: Variant in d[key]:
			if not SimDict.is_num(v) or float(v) != floorf(float(v)):
				return false
			var id: int = int(v)
			if id <= prev or s.get_captain(id) == null:
				return false
			prev = id
			out.append(id)
		if key == "leaders":
			s.leaders = out
		else:
			s.trailing = out
	return true


## Parses the event (the key is required, null means none). The start tick must lie
## inside the voyage, the phase must fit the tick, a fog bank cell must be on the map,
## lane ends inside it and the serpent's start, waypoint and position on sailable cells.
static func _load_event(s: VoyageState, d: Dictionary) -> bool:
	if not d.has("event"):
		return false
	if d["event"] == null:
		return true
	if not d["event"] is Dictionary:
		return false
	var e: VoyageEvent = VoyageEvent.from_dict(d["event"])
	if e == null or e.start_tick >= s.duration_ticks:
		return false
	if e.params.has("cell") and not s.map.is_sailable(e.params["cell"]):
		return false
	if e.kind == VoyageEvent.KIND_TAILWIND:
		for lane: Dictionary in e.params["lanes"]:
			if not s.map.in_bounds(lane["from"]) or not s.map.in_bounds(lane["to"]):
				return false
	if e.kind == VoyageEvent.KIND_SERPENT:
		var pos: Vector2 = e.params["pos"]
		if not s.map.is_sailable(e.params["start"]) or not s.map.is_sailable(e.params["waypoint"]) \
				or not s.map.is_sailable(Vector2i(pos.floor())):
			return false
	match e.phase:
		VoyageEvent.PHASE_PLANNED:
			if s.tick > e.start_tick:
				return false
		VoyageEvent.PHASE_ACTIVE:
			if s.tick <= e.start_tick or s.tick >= e.end_tick:
				return false
		VoyageEvent.PHASE_DONE:
			if s.tick < e.end_tick:
				return false
	s.event = e
	return true


## Parses balls and dropped crates into `s`. All four keys are required; ids must
## strictly increase and stay below their counter, crates must lie on the map.
static func _load_combat(s: VoyageState, d: Dictionary) -> bool:
	for key: String in ["next_ball_id", "next_drop_id"]:
		if not (SimDict.has_num(d, key) and int(d[key]) >= 1):
			return false
	for key: String in ["balls", "dropped"]:
		if not d.get(key, null) is Array:
			return false
	s.next_ball_id = int(d["next_ball_id"])
	s.next_drop_id = int(d["next_drop_id"])
	var last: int = 0
	for v: Variant in d["balls"]:
		var b: PaintBall = PaintBall.from_dict(v) if v is Dictionary else null
		if b == null or b.id <= last or b.id >= s.next_ball_id:
			return false
		last = b.id
		s.balls.append(b)
	last = 0
	for v: Variant in d["dropped"]:
		var c: DroppedCrate = DroppedCrate.from_dict(v) if v is Dictionary else null
		if c == null or c.id <= last or c.id >= s.next_drop_id \
				or not s.map.in_bounds(Vector2i(floori(c.position.x), floori(c.position.y))):
			return false
		last = c.id
		s.dropped.append(c)
	return true


## Parses merchants, their counter and due tick, and port safety into `s`. All
## four keys are required; merchant ids strictly increase below the counter, their
## positions and path cells lie on the map, and every safety key names a port that
## can exist with a whole value in 0..PORT_SAFETY_MAX.
static func _load_trade(s: VoyageState, d: Dictionary) -> bool:
	if not (SimDict.has_num(d, "next_merchant_id") and int(d["next_merchant_id"]) >= 1
			and SimDict.has_num(d, "next_merchant_tick") and int(d["next_merchant_tick"]) >= 0):
		return false
	if not d.get("merchants", null) is Array or not d.get("port_safety", null) is Dictionary \
			or not d.get("port_last_raid_tick", null) is Dictionary:
		return false
	s.next_merchant_id = int(d["next_merchant_id"])
	s.next_merchant_tick = int(d["next_merchant_tick"])
	var last: int = 0
	for v: Variant in d["merchants"]:
		var m: Merchant = Merchant.from_dict(v) if v is Dictionary else null
		if m == null or m.id <= last or m.id >= s.next_merchant_id \
				or not s.map.in_bounds(m.cell()):
			return false
		for cell: Vector2i in m.path:
			if not s.map.in_bounds(cell):
				return false
		last = m.id
		s.merchants.append(m)
	var safety: Dictionary = d["port_safety"]
	for key: Variant in safety:
		var value: Variant = safety[key]
		if not key is String or not Ports.is_possible_key(s, key) or not SimDict.is_num(value) \
				or float(value) != floorf(float(value)) or int(value) < 0 \
				or int(value) > SimConstants.PORT_SAFETY_MAX:
			return false
		s.port_safety[key] = int(value)
	var raids: Dictionary = d["port_last_raid_tick"]
	for key: Variant in raids:
		var value: Variant = raids[key]
		if not key is String or not Ports.is_possible_key(s, key) or not SimDict.is_num(value) \
				or float(value) != floorf(float(value)) or int(value) < 0:
			return false
		s.port_last_raid_tick[key] = int(value)
	return true


## Parses crates, wrecks, treasure (and its stream) and claims into `s`. False if
## any entry is malformed, out of order (ids must strictly increase) or off the map.
static func _load_loot(s: VoyageState, d: Dictionary) -> bool:
	if not d.get("treasure_rng", null) is Dictionary:
		return false
	s.treasure_rng = SeededRandom.from_dict(d["treasure_rng"])
	if s.treasure_rng == null:
		return false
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
