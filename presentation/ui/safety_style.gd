class_name SafetyStyle
extends RefCounted
## Port safety indicator rules (spec M3 T15): colour bands and bar fraction.

const GREEN: Color = Color("5aa83c")
const AMBER: Color = Color("e3a31c")
const RED: Color = Color("d9534f")


## Green above 60, amber 30 to 60, red below 30.
static func colour(safety: int) -> Color:
	if safety > 60:
		return GREEN
	if safety >= SimConstants.PORT_SAFETY_REFUSE_BELOW:
		return AMBER
	return RED


## Bar fill in 0..1 for a safety value.
static func fraction(safety: int) -> float:
	return clampf(float(safety) / float(SimConstants.PORT_SAFETY_MAX), 0.0, 1.0)
