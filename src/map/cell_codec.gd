class_name CellCodec
extends RefCounted
## Helpers for reading cells stored as [x, y] arrays.


## True if v is an Array of exactly two numbers.
static func is_cell(v: Variant) -> bool:
	if typeof(v) != TYPE_ARRAY or v.size() != 2:
		return false
	for n: Variant in v:
		if typeof(n) != TYPE_INT and typeof(n) != TYPE_FLOAT:
			return false
	return true


## Call only after is_cell(v).
static func to_cell(v: Array) -> Vector2i:
	return Vector2i(int(v[0]), int(v[1]))
