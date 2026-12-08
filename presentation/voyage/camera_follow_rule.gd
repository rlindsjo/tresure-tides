class_name CameraFollowRule
extends RefCounted
## Pure rule: does ordering a ship pull the camera back onto it?


## Only a lone ship is followed after an order; with a fleet the camera stays put
## so ordering one ship never jumps the view away from where the player is looking.
static func recentre_on_order(own_ship_count: int) -> bool:
	return own_ship_count <= 1
