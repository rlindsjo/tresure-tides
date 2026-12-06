class_name BankingSystem
extends RefCounted
## Unloading at the home dock (spec "Banking").
##
## A ship stopped on its own captain's home dock tile unloads one item every
## ITEM_TICKS: each cargo slot in slot order, then the whole purse as one item
## (if above 0). Progress counts stopped ticks on the dock, so the first item
## lands on the 10th tick (0.5 s) and a full sloop plus purse takes 40 ticks.
## Leaving (or sailing off) resets the count; what is still on board stays
## there. A ship busy claiming is left alone until that ends. Salvage
## never holds banking up: SalvageSystem yields to dock work (see DockWork).

const EVENT_ITEM_BANKED: String = "item_banked"
const EVENT_BANKING_DONE: String = "banking_done"
const ITEM_TICKS: int = 10  # 0.5 s at 20 ticks per second
const OWN_ACTIONS: Array[int] = [Ship.ActionKind.BANK]


static func run(state: VoyageState, events: Array[GameEvent]) -> void:
	for ship: Ship in state.ships:
		if not ship.can_act(OWN_ACTIONS):
			continue
		var captain: Captain = state.get_captain(ship.captain_id)
		if not DockWork.can_bank(state, ship):
			ship.clear_action()
			continue
		if ship.advance_action(Ship.ActionKind.BANK, captain.id, ITEM_TICKS) < ITEM_TICKS:
			continue
		ship.action_progress_ticks = 0
		_unload_one(state, ship, captain, events)
		if ship.cargo.is_empty() and ship.purse <= 0:
			ship.clear_action()
			events.append(GameEvent.make(EVENT_BANKING_DONE, state.tick,
				{"captain_id": captain.id, "ship_id": ship.id}))


static func _unload_one(state: VoyageState, ship: Ship, captain: Captain,
		events: Array[GameEvent]) -> void:
	var item: String = "gold"
	var amount: int = ship.purse
	if not ship.cargo.is_empty():
		item = ship.cargo.pop_front()
		amount = 1
		if item == "wood":
			captain.banked_wood += 1
		else:
			captain.banked_fish += 1
	else:
		captain.banked_gold += ship.purse
		ship.purse = 0
	events.append(GameEvent.make(EVENT_ITEM_BANKED, state.tick,
		{"captain_id": captain.id, "ship_id": ship.id, "item": item, "amount": amount}))
