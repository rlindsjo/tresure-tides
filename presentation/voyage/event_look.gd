class_name EventLook
extends RefCounted
## Pure helpers for the minimal M4 drawing: banner texts, the leader glint, lane
## streaks and the bottle bob. No nodes; the layer only draws what these return.

const BANNER_SECONDS: float = 3.0
const GLINT_PERIOD_TICKS: float = 30.0
const STREAK_COUNT: int = 6
const STREAK_PERIOD_TICKS: float = 40.0

const BANNERS: Dictionary = {
	VoyageEvent.KIND_FOG_BANK: "Fog bank!",
	VoyageEvent.KIND_TREASURE_REVEAL: "Treasure revealed!",
	VoyageEvent.KIND_TAILWIND: "Tailwind!",
	VoyageEvent.KIND_SERPENT: "Sea serpent!",
}


## The banner text for an event kind, or "" for an unknown one.
static func banner_text(kind: String) -> String:
	return String(BANNERS.get(kind, ""))


## The banner for a tick's events (the first event_started), or "".
static func banner_for(events: Array[GameEvent]) -> String:
	for e: GameEvent in events:
		if e.type == EventSystem.EVENT_STARTED:
			return banner_text(String(e.data.get("kind", "")))
	return ""


## Glint ring pulse in 0..1 for a tick position (a smooth, looping value).
static func glint_pulse(tick_pos: float) -> float:
	return 0.5 + 0.5 * sin(tick_pos / GLINT_PERIOD_TICKS * TAU)


## Glint ring radius in tiles around a ship at the given tick position.
static func glint_radius(tick_pos: float) -> float:
	return 0.7 + 0.15 * glint_pulse(tick_pos)


## Whether a captain's ships glint (it leads).
static func glints(state: VoyageState, captain_id: int) -> bool:
	return state.leaders.has(captain_id)


## Streak positions along a lane as 0..1 fractions; they move from `from` to `to`
## with time and wrap around.
static func streak_fractions(tick_pos: float) -> Array[float]:
	var out: Array[float] = []
	var base: float = fposmod(tick_pos / STREAK_PERIOD_TICKS, 1.0)
	for i: int in STREAK_COUNT:
		out.append(fposmod(base + float(i) / float(STREAK_COUNT), 1.0))
	return out


## Vertical bob in tiles for a bottle.
static func bottle_bob(tick_pos: float, bottle_id: int) -> float:
	return sin(tick_pos * 0.2 + float(bottle_id)) * 0.08
