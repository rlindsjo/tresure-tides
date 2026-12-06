class_name ShipHitTest
extends RefCounted
## Which of the player's ships a tap is on, for tap-to-select.

## A tap this close (screen pixels) to a drawn ship selects it.
const SELECT_RADIUS_PX: float = 40.0


## `ship_screen` maps ship id -> drawn screen position. Returns the id of the
## nearest ship within SELECT_RADIUS_PX of `tap` (the lower id on a tie), or -1.
static func pick(tap: Vector2, ship_screen: Dictionary) -> int:
	var best_id: int = -1
	var best_dist: float = SELECT_RADIUS_PX
	var ids: Array = ship_screen.keys()
	ids.sort()
	for id: int in ids:
		var dist: float = tap.distance_to(ship_screen[id])
		if dist <= best_dist and (best_id < 0 or dist < best_dist):
			best_id = id
			best_dist = dist
	return best_id
