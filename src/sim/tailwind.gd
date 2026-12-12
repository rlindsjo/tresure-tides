class_name Tailwind
extends RefCounted
## Reads the active tailwind event (spec M4 T5). A lane is a band of half width
## LANE_HALF_WIDTH_TILES around the segment between the centres of its `from` and `to`
## cells; a ship inside a band whose heading is within 60 degrees of the lane direction
## (cos >= LANE_ALIGN_COS) moves LANE_SPEED_FACTOR faster. One factor, never stacked.
## Computed in doubles (not Vector2) so the band edge and cos 0.5 are exact.


## The active tailwind event, or null.
static func active(state: VoyageState) -> VoyageEvent:
	var e: VoyageEvent = state.event
	if e != null and e.kind == VoyageEvent.KIND_TAILWIND and e.is_active():
		return e
	return null


## Speed multiplier for a ship at `position` (tiles) with `heading` (radians):
## LANE_SPEED_FACTOR if some lane qualifies, else 1.0.
static func factor(state: VoyageState, position: Vector2, heading: float) -> float:
	var e: VoyageEvent = active(state)
	if e == null:
		return 1.0
	for lane: Dictionary in e.params["lanes"]:
		if in_lane(lane, position, heading):
			return SimConstants.LANE_SPEED_FACTOR
	return 1.0


## True if the position lies in the lane's band (edge included) and the heading is
## aligned with the lane direction (cos exactly LANE_ALIGN_COS included).
static func in_lane(lane: Dictionary, position: Vector2, heading: float) -> bool:
	var a: Vector2i = lane["from"]
	var b: Vector2i = lane["to"]
	var ax: float = a.x + 0.5
	var ay: float = a.y + 0.5
	var dx: float = float(b.x - a.x)
	var dy: float = float(b.y - a.y)
	var length: float = sqrt(dx * dx + dy * dy)
	if length <= 0.0:
		return false
	var px: float = float(position.x) - ax
	var py: float = float(position.y) - ay
	var t: float = clampf((px * dx + py * dy) / (length * length), 0.0, 1.0)
	var ox: float = px - t * dx
	var oy: float = py - t * dy
	if sqrt(ox * ox + oy * oy) > SimConstants.LANE_HALF_WIDTH_TILES:
		return false
	return (cos(heading) * dx + sin(heading) * dy) / length >= SimConstants.LANE_ALIGN_COS
