class_name CrewTrip
extends RefCounted
## Pure rule: where the landing party is during a straight boat trip (the
## island claim). Fetch, salvage and dig use ShoreTrip. Presentation only.


## Shore party on a boat trip: how far (0..1) the pirates are from the boat
## towards the target. They step out when the boat lands, work, and return
## before it leaves. -1.0 when no boat trip is in progress.
static func shore_reach(kind: int, progress_ticks: int, total_ticks: int) -> float:
	if not BoatTrip.uses_boat(kind) or total_ticks <= 0:
		return -1.0
	var t: float = float(progress_ticks) / float(total_ticks)
	var a: float = BoatTrip.OUT_END
	var b: float = BoatTrip.BACK_START
	if t < a or t > b:
		return -1.0
	var third: float = (b - a) / 3.0
	if t < a + third:
		return (t - a) / third
	if t < b - third:
		return 1.0
	return (b - t) / third


## Shore party offset from the ship centre in tiles, or null when not ashore.
static func shore_offset(state: VoyageState, ship: Ship) -> Variant:
	var r: float = shore_reach(ship.action_kind, ship.action_progress_ticks,
			ship.action_total_ticks)
	if r < 0.0:
		return null
	var full: Variant = BoatTrip.target_offset(state, ship)
	if full == null:
		return null
	var target: Vector2 = full
	var landing: Vector2 = BoatTrip.clipped_landing(state.map, ship.position, target)
	return landing.lerp(target, r)
