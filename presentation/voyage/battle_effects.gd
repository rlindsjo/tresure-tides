class_name BattleEffects
extends RefCounted
## Pure planner: turns one tick's events into the effects to show (spec M3 T14).
## Each effect is {"kind": "splash" | "mist", "pos": Vector2 (tiles), "slot": int}
## where slot is the shooter's captain slot (-1: neutral water colour).

const KIND_SPLASH: String = "splash"
const KIND_MIST: String = "mist"
## Dropped crates fade out over their last 3 seconds.
const FADE_TICKS: int = 60


static func plan(events: Array[GameEvent], state: VoyageState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: GameEvent in events:
		match e.type:
			CannonSystem.EVENT_SHOT_MISSED:
				var to: Variant = SimDict.to_vec2(e.data.get("to", null))
				if to != null:
					out.append({"kind": KIND_SPLASH, "pos": to,
						"slot": _slot(state, int(e.data.get("captain_id", -1)))})
			CannonSystem.EVENT_SHIP_HIT:
				var ship: Ship = state.get_ship(int(e.data.get("ship_id", -1)))
				if ship != null:
					var slot: int = _slot(state, int(e.data.get("shooter_captain_id", -1)))
					out.append({"kind": KIND_SPLASH, "pos": ship.position, "slot": slot})
					out.append({"kind": KIND_MIST, "pos": ship.position, "slot": slot})
			MerchantSystem.EVENT_MERCHANT_HIT:
				var pos: Variant = _merchant_pos(state, int(e.data.get("merchant_id", -1)))
				if pos != null:
					var slot2: int = _slot(state, int(e.data.get("captain_id", -1)))
					out.append({"kind": KIND_SPLASH, "pos": pos, "slot": slot2})
					out.append({"kind": KIND_MIST, "pos": pos, "slot": slot2})
	return out


## Opacity of a dropped crate: 1 until the last FADE_TICKS, then linear to 0.
static func crate_alpha(expires_tick: int, tick: int) -> float:
	return clampf(float(expires_tick - tick) / float(FADE_TICKS), 0.0, 1.0)


## Where a ball is drawn at `tick_pos` (tick plus fraction), clamped to its flight.
static func ball_position(ball: PaintBall, tick_pos: float) -> Vector2:
	var t: float = clampf((tick_pos - float(ball.fire_tick))
		/ float(ball.arrive_tick - ball.fire_tick), 0.0, 1.0)
	return ball.from.lerp(ball.to, t)


static func _slot(state: VoyageState, captain_id: int) -> int:
	var c: Captain = state.get_captain(captain_id)
	return c.slot if c != null else -1


static func _merchant_pos(state: VoyageState, id: int) -> Variant:
	for m: Merchant in state.merchants:
		if m.id == id:
			return m.position
	return null
