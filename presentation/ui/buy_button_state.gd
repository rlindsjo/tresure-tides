class_name BuyButtonState
extends RefCounted
## What the buy-sloop button shows for the selected ship, from the same rules
## the simulation applies (ShipPurchase), so the HUD never duplicates them.


## {visible, enabled, text, caption}. Visible only at an own harbour; enabled
## when ShipPurchase.can_buy gives no reason, else the caption says why.
static func of(state: VoyageState, ship_id: int) -> Dictionary:
	var ship: Ship = state.get_ship(ship_id)
	var out: Dictionary = {"visible": false, "enabled": false, "text": text(),
		"caption": ""}
	if ship == null or not ShipPurchase.at_own_harbour(state, ship):
		return out
	var reason: String = ShipPurchase.can_buy(state, ship_id)
	out["visible"] = true
	out["enabled"] = reason == ""
	out["caption"] = caption_for(reason)
	return out


static func text() -> String:
	return "Buy sloop (%d gold)" % FleetRules.SHIP_PRICE


## Short caption for a can_buy reason ("" for none).
static func caption_for(reason: String) -> String:
	match reason:
		"":
			return ""
		ShipPurchase.REASON_NOT_ENOUGH_GOLD:
			return "Need %d gold on board" % FleetRules.SHIP_PRICE
		ShipPurchase.REASON_FLEET_FULL:
			return "Fleet is full"
		ShipPurchase.REASON_NOT_AT_HARBOUR:
			return "Stop the ship first"
	return "Can't buy now"
