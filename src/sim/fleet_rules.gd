class_name FleetRules
extends RefCounted
## Fleet limits and prices (design.md "Fleet").

## Most ships one captain may have.
const MAX_SHIPS: int = 3
## Gold a new sloop costs.
const SHIP_PRICE: int = 10
## The class of ship that can be bought without a shipyard.
const BUYABLE_CLASS: int = ShipClass.Kind.SLOOP
## Gold per class (index = ShipClass.Kind): sloop, brigantine, galleon (spec M5 [start]).
const PRICES: Array[int] = [SHIP_PRICE, 25, 45]


static func price(kind: int) -> int:
	return PRICES[kind]
