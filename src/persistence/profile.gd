class_name Profile
extends RefCounted
## The profile part of a save: plain ints, as a dictionary (docs/specs/m5.md "Save format").

const KEYS: Array[String] = ["voyages_played", "chart_seed", "chart_counter", "created_at"]


## chart_seed is masked to 53 bits so every profile validates.
static func new_profile(created_at: int, chart_seed: int = 0) -> Dictionary:
	return {"voyages_played": 0, "chart_seed": chart_seed & 0x1FFFFFFFFFFFFF, "chart_counter": 0,
		"created_at": created_at}


## True if d has exactly the profile keys, each a whole number from 0 up to 2^53.
static func is_valid(d: Variant) -> bool:
	if not d is Dictionary:
		return false
	var p: Dictionary = d
	if p.size() != KEYS.size():
		return false
	for key: String in KEYS:
		if not HarbourDict.has_int_in(p, key, 0, int(HarbourDict.MAX_EXACT)):
			return false
	return true
