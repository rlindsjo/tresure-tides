class_name BuyButtonState
extends RefCounted
## What a buy-ship button shows for the selected ship, from the same rules
## the simulation applies (ShipPurchase), so the HUD never duplicates them.


## {visible, enabled, text, caption} for buying a `ship_class` (a class name,
## see BuyShipCommand). Visible only at an own harbour, and for a class other
## than the sloop only when the captain may buy it; enabled when
## ShipPurchase.can_buy gives no reason, else the caption says why.
static func of(state: VoyageState, ship_id: int,
		ship_class: String = BuyShipCommand.DEFAULT_CLASS) -> Dictionary:
	var ship: Ship = state.get_ship(ship_id)
	var out: Dictionary = {"visible": false, "enabled": false, "text": text(ship_class),
		"caption": ""}
	if ship == null or not ShipPurchase.at_own_harbour(state, ship):
		return out
	var kind: int = VoyageBonuses.kind_of(ship_class)
	if ship_class != BuyShipCommand.DEFAULT_CLASS \
			and not VoyageBonuses.buyable_kinds(state, ship.captain_id).has(kind):
		return out
	var reason: String = ShipPurchase.can_buy(state, ship_id, ship_class)
	out["visible"] = true
	out["enabled"] = reason == ""
	out["caption"] = caption_for(reason, FleetRules.price(kind))
	return out


static func text(ship_class: String = BuyShipCommand.DEFAULT_CLASS) -> String:
	return "Buy %s (%d gold)" % [ship_class, FleetRules.price(VoyageBonuses.kind_of(ship_class))]


## Short caption for a can_buy reason ("" for none); `price` is the class's.
static func caption_for(reason: String, price: int = FleetRules.SHIP_PRICE) -> String:
	match reason:
		"":
			return ""
		ShipPurchase.REASON_NOT_ENOUGH_GOLD:
			return "Need %d gold on board" % price
		ShipPurchase.REASON_FLEET_FULL:
			return "Fleet is full"
		ShipPurchase.REASON_NOT_AT_HARBOUR:
			return "Stop the ship first"
	return "Can't buy now"
