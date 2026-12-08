class_name VoyageMode
extends RefCounted
## The three timed voyage modes. A voyage does not store its mode: the
## duration in seconds is the mode.

enum { SPRINT, STANDARD, LONG_HAUL }

const ALL: Array[int] = [SPRINT, STANDARD, LONG_HAUL]


static func is_valid(mode: int) -> bool:
	return mode in ALL


## Duration in seconds, or 0.0 for an invalid mode.
static func seconds(mode: int) -> float:
	match mode:
		SPRINT:
			return SimConstants.MODE_SPRINT_SECONDS
		STANDARD:
			return SimConstants.MODE_STANDARD_SECONDS
		LONG_HAUL:
			return SimConstants.MODE_LONG_HAUL_SECONDS
	return 0.0


static func name_of(mode: int) -> String:
	match mode:
		SPRINT:
			return "Sprint"
		STANDARD:
			return "Standard"
		LONG_HAUL:
			return "Long haul"
	return ""


## The mode whose duration is exactly `duration`, else -1.
static func from_seconds(duration: float) -> int:
	for mode: int in ALL:
		if seconds(mode) == duration:
			return mode
	return -1
