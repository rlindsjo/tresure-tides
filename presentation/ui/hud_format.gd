class_name HudFormat
extends RefCounted
## Pure text and list helpers for the HUD.

const EMPTY_SLOT: String = "empty"


## Remaining time as m:ss from the tick counts: never negative, 0:00 at the end.
## Partial seconds round up, so the clock reads 0:00 only when time is up.
static func time_text(duration_ticks: int, tick: int) -> String:
	var remaining: int = maxi(duration_ticks - tick, 0)
	var seconds: int = ceili(float(remaining) / float(SimConstants.TICKS_PER_SECOND))
	return "%d:%02d" % [seconds / 60, seconds % 60]


## One entry per cargo slot of the ship's class: "wood", "fish" or "empty".
static func cargo_slots(ship: Ship) -> Array[String]:
	var out: Array[String] = []
	var slots: int = ShipClass.cargo_slots(ship.ship_class)
	for i: int in maxi(slots, ship.cargo.size()):
		out.append(ship.cargo[i] if i < ship.cargo.size() else EMPTY_SLOT)
	return out


## "12 gold, 3 wood" style list of the non-zero amounts, or "nothing".
static func amounts_text(gold: int, wood: int, fish: int) -> String:
	var parts: Array[String] = []
	if gold > 0:
		parts.append("%d gold" % gold)
	if wood > 0:
		parts.append("%d wood" % wood)
	if fish > 0:
		parts.append("%d fish" % fish)
	return ", ".join(parts) if not parts.is_empty() else "nothing"
