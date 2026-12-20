class_name SalvageSystem
extends RefCounted
## Salvaging wrecks, fetching beach crates and digging treasure (spec M2e).
##
## A ship works only the site of its work plan (`Ship.work`, set by a work
## order, see WorkOrders), and only while stopped on the plan's stop cell. Plain
## sailing to a stop cell works nothing. Progress is kept on the ship
## (action_progress_ticks of action_total_ticks); the tick that brings it to the
## total completes the work and ends the order. Moving, leaving the stop cell,
## or the site going away or no longer fitting resets it (WorkOrders.run then
## cancels the order). Total ticks follow the plan's boat and walk lengths.
## Ships are processed in ship id order, so on a shared wreck the lower id
## wins a tie and the other then sees what is left.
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
		var plan: WorkPlan = ship.work
		if DockWork.pending(state, ship) or plan == null or not ship.is_stopped() \
				or ship.cell() != plan.stop or WorkOrders.status(state, ship, plan) != "":
			ship.clear_action()  # dock work goes first; a missing site is ended by WorkOrders
			continue
		var captain: Captain = state.get_captain(ship.captain_id)
		match plan.site_kind:
			WorkSiteCommand.KIND_WRECK:
				var wreck: Wreck = state.get_wreck(plan.site_id)
				var work_ticks: int = VoyageBonuses.scale(
					SimConstants.salvage_ticks(plan.boat_tiles),
					VoyageBonuses.value(state, ship.captain_id, VoyageBonuses.SALVAGE_PERCENT))
				if ship.advance_action(Ship.ActionKind.SALVAGE, wreck.id, work_ticks,
						wreck.tile) >= work_ticks:
					_finish_wreck(state, ship, captain, wreck, events)
			WorkSiteCommand.KIND_CRATE:
				var crate: Crate = state.get_crate(plan.site_id)
				var fetch_ticks: int = SimConstants.fetch_ticks(plan.walk_tiles, plan.boat_tiles)
				if ship.advance_action(Ship.ActionKind.FETCH, crate.id, fetch_ticks,
						crate.tile) >= fetch_ticks:
					_finish_fetch(state, ship, crate, events)
			_:
				var spot: TreasureSpot = state.get_treasure(plan.site_id)
				var dig_ticks: int = SimConstants.dig_ticks(plan.walk_tiles, plan.boat_tiles)
				if ship.advance_action(Ship.ActionKind.DIG, spot.id, dig_ticks,
						spot.tile) >= dig_ticks:
					_finish_dig(state, ship, spot, events)


static func _finish_fetch(state: VoyageState, ship: Ship, crate: Crate,
		events: Array[GameEvent]) -> void:
	ship.clear_action()
	ship.clear_order()
	ship.cargo.append(crate.kind)
	crate.respawn_at = state.tick + CrateSystem.RESPAWN_TICKS
	events.append(GameEvent.make(CrateSystem.EVENT_CRATE_COLLECTED, state.tick,
		{"captain_id": ship.captain_id, "ship_id": ship.id, "crate_id": crate.id,
			"kind": crate.kind, "fetched": true}))


static func _finish_wreck(state: VoyageState, ship: Ship, captain: Captain, wreck: Wreck,
		events: Array[GameEvent]) -> void:
	ship.clear_action()
	ship.clear_order()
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
	ship.clear_order()
	spot.dug = true
	spot.respawn_at = state.tick + TreasureRespawn.delay(state)
	ship.purse += TREASURE_GOLD
	events.append(GameEvent.make(EVENT_TREASURE_DUG, state.tick,
		{"captain_id": ship.captain_id, "ship_id": ship.id, "spot_id": spot.id,
			"gold": TREASURE_GOLD}))
