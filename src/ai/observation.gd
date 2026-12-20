class_name Observation
extends RefCounted
## What one AI captain may know right now, as plain data. Built from the
## VoyageState by `build` and holding no reference back to it, so the AI cannot
## read anything it cannot see. Entries are small dictionaries, each list sorted by id.
##
## Rules: own ships and ports in full; rival ships and merchants only inside the
## vision octagon of an own ship (Visibility); crates, wrecks and dropped crates
## only on cells already revealed in the fog. A revealed crate counts as present
## unless its cell is in sight right now and it is respawning. Treasure only if
## known; claims only on islands whose dock the captain has seen. Rival port
## safety is not included.
##
## Wreck contents are not on the player's screen, so out of sight they are frozen
## at what the captain last saw (`wreck_memory`, kept by the caller, e.g.
## AiVoyage). Claims and known undug treasure are live on revealed cells, as for
## the player (owner, 2026-12-05: explored tiles show claims live).
##
## M4-T7: bottles only while in sight now (Visibility.can_see, so a bottle inside
## an active fog bank shows only within FOG_BANK_VISION); whether this captain is
## trailing (public: the ranking is on the HUD); the active fog bank's cell and
## radius (event params are public in `event_started`).

var tick: int = 0
var duration_ticks: int = 0
var captain_id: int = -1
var slot: int = 0
var home_dock: Vector2i = Vector2i.ZERO
var banked: Dictionary = {}
## {id, ship_class, position, cell, cargo, slots, purse, stopped, has_order,
## action_kind, action_target_id, drenched, speed, has_claim_order, work_kind,
## work_id (the ship's work plan: "" and -1 without one), target_kind,
## target_id}; speed is the effective one, slowed by paint and raised by a tailwind lane; target_* is the
## cannon target ("" and -1 for none)
var own_ships: Array[Dictionary] = []
## {id, captain_id, ship_class, position, cargo_count, drenched}
var other_ships: Array[Dictionary] = []
## {id, position, port_key, untouchable, cargo_count, starting_cargo, hits,
## role}; untouchable merchants
## (fleeing or leaving) cannot be shot
var merchants: Array[Dictionary] = []
## {id, tile, landing, kind, present}
var crates: Array[Dictionary] = []
## {id, tile, landing, cargo, gold, map_piece}
var wrecks: Array[Dictionary] = []
## {id, position, kind, expires_tick}
var dropped: Array[Dictionary] = []
## {id, tile, access, walk_tiles, boat_tiles}: known and not yet dug
var treasure: Array[Dictionary] = []
## {island_id, owner, dock, harbour}: owner -1 is unclaimed; dock is where a ship
## claims it; ships can be bought at the dock of a held harbour island
var claims: Array[Dictionary] = []
## Own ports: {key, cell, is_home, safety, recent_raid}; recent_raid is true
## when the port was raided in the last RECENT_RAID_TICKS
var ports: Array[Dictionary] = []
## T9: {cell, new_cells}: revealed sailable cells on a 4-tile grid next to
## fog, with the new cells a trip there is expected to reveal (4 per unrevealed
## probe 4 tiles away in the four directions)
var frontier: Array[Dictionary] = []
## Every captain's home dock (no shooting within HOME_ZONE_TILES of any)
var home_docks: Array[Vector2i] = []
## {id, tile, expires_tick}: bottles in sight now
var bottles: Array[Dictionary] = []
## True if this captain is in state.trailing (last place, catch-up)
var trailing: bool = false
## The active fog bank {cell, radius}, or empty when none is active
var fog_bank: Dictionary = {}

## 30 s: a raid this recent counts as "just happened".
const RECENT_RAID_TICKS: int = 600
const FRONTIER_STRIDE: int = 4
const NEW_CELLS_PER_PROBE: int = 4


## Null for an unknown captain. `wreck_memory` ({wreck id: {cargo, gold, map_piece}})
## is updated for every wreck in sight and read for the others; pass the same
## dictionary every tick. Without a memory entry the live contents are used.
static func build(state: VoyageState, captain_id_in: int,
		wreck_memory: Dictionary = {}) -> Observation:
	var captain: Captain = state.get_captain(captain_id_in)
	if captain == null:
		return null
	var o := Observation.new()
	o.tick = state.tick
	o.duration_ticks = state.duration_ticks
	o.captain_id = captain.id
	o.slot = captain.slot
	o.home_dock = captain.home_dock
	o.banked = captain.banked_dict()
	for ship: Ship in Visibility.visible_ships(state, captain.id):
		if ship.captain_id == captain.id:
			o.own_ships.append(_own_ship(ship, Tailwind.factor(state, ship.position, ship.heading)))
		else:
			o.other_ships.append({"id": ship.id, "captain_id": ship.captain_id,
				"ship_class": ship.ship_class, "position": ship.position,
				"cargo_count": ship.cargo.size(), "drenched": ship.drenched_ticks > 0})
	for m: Merchant in state.merchants:
		if Visibility.can_see(state, captain.id, m.position):
			o.merchants.append({"id": m.id, "position": m.position, "port_key": m.port_key,
				"untouchable": m.is_untouchable(), "cargo_count": m.cargo.size(),
				"starting_cargo": m.starting_cargo, "hits": m.hits, "role": m.role})
	for crate: Crate in state.crates:
		if Visibility.is_revealed(state, captain.id, crate.tile):
			var in_sight: bool = Visibility.can_see(state, captain.id, _centre(crate.tile))
			o.crates.append({"id": crate.id, "tile": crate.tile, "landing": crate.landing,
				"kind": crate.kind, "walk_tiles": crate.walk_tiles,
				"boat_tiles": crate.boat_tiles, "present": crate.is_present() or not in_sight,
				"in_sight": in_sight})
	for wreck: Wreck in state.wrecks:
		if Visibility.is_revealed(state, captain.id, wreck.tile):
			if Visibility.can_see(state, captain.id, _centre(wreck.tile)) \
					or not wreck_memory.has(wreck.id):
				wreck_memory[wreck.id] = {"cargo": wreck.cargo.duplicate(), "gold": wreck.gold,
					"map_piece": wreck.map_piece}
			var seen: Dictionary = wreck_memory[wreck.id]
			o.wrecks.append({"id": wreck.id, "tile": wreck.tile, "landing": wreck.landing,
				"boat_tiles": wreck.boat_tiles,
				"cargo": seen["cargo"].duplicate(), "gold": seen["gold"],
				"map_piece": seen["map_piece"]})
	for drop: DroppedCrate in state.dropped:
		# Revealed-tile rule as before; inside an active fog bank it must also be seen (M4 T4).
		if Visibility.is_revealed(state, captain.id, Vector2i(drop.position.floor())) \
				and (not FogBank.contains(state, drop.position)
					or Visibility.can_see(state, captain.id, drop.position)):
			o.dropped.append({"id": drop.id, "position": drop.position, "kind": drop.kind,
				"expires_tick": drop.expires_tick})
	for spot: TreasureSpot in state.treasure:
		if not spot.dug and captain.known_treasure.has(spot.id):
			o.treasure.append({"id": spot.id, "tile": spot.tile, "access": spot.access,
				"walk_tiles": spot.walk_tiles, "boat_tiles": spot.boat_tiles})
	for claim: IslandClaim in state.claims:
		var island: IslandSite = state.map.get_island(claim.island_id)
		if island != null and Visibility.is_revealed(state, captain.id, island.dock):
			o.claims.append({"island_id": claim.island_id, "owner": claim.owner,
				"dock": island.dock, "harbour": island.harbour})
	for port: Ports.Port in Ports.of_captain(state, captain.id):
		o.ports.append({"key": port.key, "cell": port.cell, "is_home": port.is_home,
			"safety": Ports.safety(state, port.key),
			"recent_raid": state.port_last_raid_tick.has(port.key)
				and state.tick - int(state.port_last_raid_tick[port.key]) < RECENT_RAID_TICKS})
	for bottle: Bottle in state.bottles:  # sorted by id
		if Visibility.can_see(state, captain.id, _centre(bottle.tile)):
			o.bottles.append({"id": bottle.id, "tile": bottle.tile,
				"expires_tick": bottle.expires_tick})
	o.trailing = state.trailing.has(captain.id)
	var bank: VoyageEvent = FogBank.active(state)
	if bank != null:
		o.fog_bank = {"cell": bank.params["cell"], "radius": SimConstants.FOG_BANK_RADIUS_TILES}
	o.home_docks = state.map.home_docks.duplicate()
	o.frontier = _frontier(state, captain)
	return o


static func _frontier(state: VoyageState, captain: Captain) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var m: SeaMap = state.map
	var probes: Array[Vector2i] = [Vector2i(FRONTIER_STRIDE, 0), Vector2i(-FRONTIER_STRIDE, 0),
		Vector2i(0, FRONTIER_STRIDE), Vector2i(0, -FRONTIER_STRIDE)]
	for y: int in range(0, m.height, FRONTIER_STRIDE):
		for x: int in range(0, m.width, FRONTIER_STRIDE):
			if captain.fog[y * m.width + x] != 1 or not Passability.is_open(m, Vector2i(x, y)):
				continue
			var fresh: int = 0
			for p: Vector2i in probes:
				var c := Vector2i(x, y) + p
				if m.in_bounds(c) and captain.fog[c.y * m.width + c.x] != 1:
					fresh += 1
			if fresh > 0:
				out.append({"cell": Vector2i(x, y), "new_cells": fresh * NEW_CELLS_PER_PROBE})
	return out


## The own ship's view by id, or an empty dictionary.
func own_ship(ship_id: int) -> Dictionary:
	for s: Dictionary in own_ships:
		if s["id"] == ship_id:
			return s
	return {}


## True if `position` (tile units) lies inside the active fog bank (boundary
## included, as FogBank.contains); false when none is active.
func in_fog_bank(position: Vector2) -> bool:
	if fog_bank.is_empty():
		return false
	return position.distance_to(_centre(fog_bank["cell"])) <= float(fog_bank["radius"])


static func _own_ship(ship: Ship, lane_factor: float) -> Dictionary:
	return {"id": ship.id, "ship_class": ship.ship_class, "position": ship.position,
		"cell": ship.cell(), "cargo": ship.cargo.duplicate(),
		"slots": ShipClass.cargo_slots(ship.ship_class), "purse": ship.purse,
		"stopped": ship.is_stopped(), "has_order": ship.order_kind != Ship.OrderKind.NONE,
		"action_kind": ship.action_kind, "action_target_id": ship.action_target_id,
		"has_claim_order": ship.order_kind == Ship.OrderKind.CLAIM,
		"work_kind": "" if ship.work == null else ship.work.site_kind,
		"work_id": -1 if ship.work == null else ship.work.site_id,
		"drenched": ship.drenched_ticks > 0,
		"target_kind": ship.target_kind, "target_id": ship.target_id,
		"speed": ShipClass.speed(ship.ship_class) * PaintRules.speed_factor(ship.paint_coverage) \
			* lane_factor}


static func _centre(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)
