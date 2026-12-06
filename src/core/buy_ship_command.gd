class_name BuyShipCommand
extends ShipCommand
## Order a stopped ship at its captain's harbour to buy another ship. The
## ship_id is the buyer; the bought ship's class is fixed (FleetRules).


func type() -> String:
	return "buy_ship"
