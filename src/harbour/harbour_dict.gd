class_name HarbourDict
extends RefCounted
## Strict helpers for harbour from_dict() parsing. State holds ints only; JSON
## gives floats, so a float is accepted only when it is a whole number.

## Largest magnitude a JSON float holds exactly (2^53).
const MAX_EXACT: float = 9007199254740992.0


## True if v is an int, or a finite float with no fractional part.
static func is_int(v: Variant) -> bool:
	if v is int:
		return true
	if v is float:
		var f: float = v
		return is_finite(f) and absf(f) <= MAX_EXACT and f == floorf(f)
	return false


## True if d[key] exists, is an int (see is_int) and lies in lo..hi.
static func has_int_in(d: Dictionary, key: String, lo: int, hi: int) -> bool:
	if not d.has(key) or not is_int(d[key]):
		return false
	var n: int = int(d[key])
	return n >= lo and n <= hi
