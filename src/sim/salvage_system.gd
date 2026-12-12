class_name SalvageSystem
extends RefCounted
## Salvaging wrecks, fetching beach crates and digging treasure (spec "Fetch,
## salvage, dig").
##
## A ship works only while stopped exactly on a landing cell. Per tick it picks
## one target there, in this order, each by lowest id: (1) a wreck with that
## landing that has loot for the free slots, (2) a present beach crate with that
## landing, if a slot is free, (3) a known, undug treasure spot with that
## access cell. Progress is kept on the ship (action_progress_ticks of
## action_total_ticks); the tick that brings it to the total completes the
## work. Moving, leaving the landing cell, or the target going away or no
## longer fitting resets it. Ships are processed in ship id order, so on a
## shared target the lower id wins a tie and the other then sees what is left.
## A ship busy with another kind of action (claim, banking) is left alone, and
## dock work (DockWork) goes before any of this: work in progress yields to it.
## Fish are not worked here: CrateSystem takes them by sailing over.

const EVENT_WRECK_SALVAGED: String = "wreck_salvaged"
const EVENT_WRECK_EMPTIED: String = "wreck_emptied"
const EVENT_TREASURE_DUG: String = "treasure_dug"
const WORK_TICKS: int = SimConstants.SALVAGE_WORK_TICKS
const TREASURE_GOLD: int = 5
const OWN_ACTIONS: Array[int] = [Ship.ActionKind.SALVAGE, Ship.ActionKind.DIG,
	Ship.ActionKind.FETCH]


static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	for ship: Ship in state.ships:
		if not ship.can_act(OWN_ACTIONS):
			continue
		if DockWork.pending(state, ship):
			ship.clear_action()  # dock work goes first; work in progress is dropped
			continue
		if not ship.is_stopped():
			ship.clear_action()
			continue
		var captain: Captain = state.get_captain(ship.captain_id)
		var wreck: Wreck = _find_wreck(state, ship)
		if wreck != null:
			var work_ticks: int = VoyageBonuses.scale(SimConstants.salvage_ticks(wreck.boat_tiles),
				VoyageBonuses.value(state, ship.captain_id, VoyageBonuses.SALVAGE_PERCENT))
			if ship.advance_action(Ship.ActionKind.SALVAGE, wreck.id, work_ticks,
					wreck.tile) >= work_ticks:
				_finish_wreck(state, ship, captain, wreck, events)
			continue
		var crate: Crate = _find_crate(state, ship)
		if crate != null:
			var fetch_ticks: int = SimConstants.fetch_ticks(crate.walk_tiles, crate.boat_tiles)
			if ship.advance_action(Ship.ActionKind.FETCH, crate.id, fetch_ticks,
					crate.tile) >= fetch_ticks:
				_finish_fetch(state, ship, crate, events)
			continue
		var spot: TreasureSpot = _find_spot(state, ship, captain)
		if spot != null:
			var dig_ticks: int = SimConstants.dig_ticks(spot.walk_tiles, spot.boat_tiles)
			if ship.advance_action(Ship.ActionKind.DIG, spot.id, dig_ticks,
					spot.tile) >= dig_ticks:
				_finish_dig(state, ship, spot, events)
			continue
		ship.clear_action()


static func _find_wreck(state: VoyageState, ship: Ship) -> Wreck:
	var free: int = ShipClass.cargo_slots(ship.ship_class) - ship.cargo.size()
	for wreck: Wreck in state.wrecks:
		if wreck.landing == ship.cell() and wreck.has_loot_for(free):
			return wreck
	return null


static func _find_crate(state: VoyageState, ship: Ship) -> Crate:
	if ship.cargo.size() >= ShipClass.cargo_slots(ship.ship_class):
		return null
	for crate: Crate in state.crates:
		if crate.is_beach() and crate.is_present() and crate.landing == ship.cell():
			return crate
	return null


static func _find_spot(state: VoyageState, ship: Ship, captain: Captain) -> TreasureSpot:
	for spot: TreasureSpot in state.treasure:
		if not spot.dug and captain.known_treasure.has(spot.id) and spot.access == ship.cell():
			return spot
	return null


static func _finish_fetch(state: VoyageState, ship: Ship, crate: Crate,
		events: Array[GameEvent]) -> void:
	ship.clear_action()
	ship.cargo.append(crate.kind)
	crate.respawn_at = state.tick + CrateSystem.RESPAWN_TICKS
	events.append(GameEvent.make(CrateSystem.EVENT_CRATE_COLLECTED, state.tick,
		{"captain_id": ship.captain_id, "ship_id": ship.id, "crate_id": crate.id,
			"kind": crate.kind, "fetched": true}))


static func _finish_wreck(state: VoyageState, ship: Ship, captain: Captain, wreck: Wreck,
		events: Array[GameEvent]) -> void:
	ship.clear_action()
	var taken_gold: int = wreck.gold
	ship.purse += wreck.gold
	wreck.gold = 0
	var taken: Array[String] = []
	var slots: int = ShipClass.cargo_slots(ship.ship_class)
	while not wreck.cargo.is_empty() and ship.cargo.size() < slots:
		var item: String = wreck.cargo.pop_front()
		ship.cargo.append(item)
		taken.append(item)
	var had_piece: bool = wreck.map_piece
	wreck.map_piece = false
	events.append(GameEvent.make(EVENT_WRECK_SALVAGED, state.tick,
		{"captain_id": ship.captain_id, "ship_id": ship.id, "wreck_id": wreck.id,
			"gold": taken_gold,
			"cargo": taken, "map_piece": had_piece}))
	if had_piece:
		TreasureReveal.reveal_nearest(state, captain, wreck.landing, events)
	if wreck.is_empty():
		state.wrecks.erase(wreck)
		events.append(GameEvent.make(EVENT_WRECK_EMPTIED, state.tick, {"wreck_id": wreck.id}))


static func _finish_dig(state: VoyageState, ship: Ship, spot: TreasureSpot,
		events: Array[GameEvent]) -> void:
	ship.clear_action()
	spot.dug = true
	spot.respawn_at = state.tick + TreasureRespawn.delay(state)
	ship.purse += TREASURE_GOLD
	events.append(GameEvent.make(EVENT_TREASURE_DUG, state.tick,
		{"captain_id": ship.captain_id, "ship_id": ship.id, "spot_id": spot.id,
			"gold": TREASURE_GOLD}))
