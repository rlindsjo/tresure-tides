class_name SalvageSystem
extends RefCounted
## Salvaging wrecks and digging treasure (spec "Wrecks", "Treasure").
##
## A stopped ship works on one target at a time: the lowest-id wreck within
## Chebyshev distance 1 that has something the ship can take, otherwise the
## lowest-id known, undug treasure spot whose access tile is within Chebyshev
## distance 1. (A wreck whose remaining cargo does not fit and has no gold or
## map piece is not a target: no progress, no events, no loop.) Moving, or the
## target going away, resets progress. Ships are processed in ship id
## order, so on a shared wreck the lower id completes first on a tie and takes
## what fits; the other ship then sees what is left. A ship busy with another
## kind of action (claim, banking) is left alone, and dock work (DockWork:
## banking at home with something aboard, a claim order on the island's dock)
## goes before any salvage or digging: salvage in progress yields to it.

const EVENT_WRECK_SALVAGED: String = "wreck_salvaged"
const EVENT_WRECK_EMPTIED: String = "wreck_emptied"
const EVENT_TREASURE_DUG: String = "treasure_dug"
const WORK_TICKS: int = 3 * SimConstants.TICKS_PER_SECOND
const TREASURE_GOLD: int = 5
const OWN_ACTIONS: Array[int] = [Ship.ActionKind.SALVAGE, Ship.ActionKind.DIG]


static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	for ship: Ship in state.ships:
		if not ship.can_act(OWN_ACTIONS):
			continue
		if DockWork.pending(state, ship):
			ship.clear_action()  # dock work goes first; salvage in progress is dropped
			continue
		var captain: Captain = state.get_captain(ship.captain_id)
		var wreck: Wreck = _find_wreck(state, ship) if ship.is_stopped() else null
		var spot: TreasureSpot = null
		if wreck == null and ship.is_stopped():
			spot = _find_spot(state, ship, captain)
		if wreck != null:
			if ship.advance_action(Ship.ActionKind.SALVAGE, wreck.id) >= WORK_TICKS:
				_finish_wreck(state, ship, captain, wreck, events)
		elif spot != null:
			if ship.advance_action(Ship.ActionKind.DIG, spot.id) >= WORK_TICKS:
				_finish_dig(state, ship, spot, events)
		else:
			ship.clear_action()


static func _near(a: Vector2i, b: Vector2i) -> bool:
	return maxi(absi(a.x - b.x), absi(a.y - b.y)) <= 1


static func _find_wreck(state: VoyageState, ship: Ship) -> Wreck:
	var free: int = ShipClass.cargo_slots(ship.ship_class) - ship.cargo.size()
	for wreck: Wreck in state.wrecks:
		if _near(ship.cell(), wreck.tile) and wreck.has_loot_for(free):
			return wreck
	return null


static func _find_spot(state: VoyageState, ship: Ship, captain: Captain) -> TreasureSpot:
	for spot: TreasureSpot in state.treasure:
		if not spot.dug and captain.known_treasure.has(spot.id) and _near(ship.cell(), spot.access):
			return spot
	return null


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
	ship.purse += TREASURE_GOLD
	events.append(GameEvent.make(EVENT_TREASURE_DUG, state.tick,
		{"captain_id": ship.captain_id, "ship_id": ship.id, "spot_id": spot.id,
			"gold": TREASURE_GOLD}))
