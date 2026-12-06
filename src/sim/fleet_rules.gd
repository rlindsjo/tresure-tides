class_name FleetRules
extends RefCounted
## Fleet limits and prices (design.md "Fleet").

## Most ships one captain may have.
const MAX_SHIPS: int = 3
## Gold a new ship costs.
const SHIP_PRICE: int = 10
## The class of ship that can be bought.
const BUYABLE_CLASS: int = ShipClass.Kind.SLOOP
