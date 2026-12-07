class_name SimDict
extends RefCounted
## Small helpers for strict from_dict() parsing in sim classes.


static func is_num(v: Variant) -> bool:
	return v is int or v is float


## True if d[key] exists and is a number.
static func has_num(d: Dictionary, key: String) -> bool:
	return d.has(key) and is_num(d[key])


## A finite Vector2 from a two-number array, else null.
static func to_vec2(v: Variant) -> Variant:
	if not v is Array or v.size() != 2 or not is_num(v[0]) or not is_num(v[1]):
		return null
	var out := Vector2(float(v[0]), float(v[1]))
	if not is_finite(out.x) or not is_finite(out.y):
		return null
	return out


## Cells as an Array of [x, y] arrays.
static func cells_to_array(cells: Array[Vector2i]) -> Array:
	var out: Array = []
	for c: Vector2i in cells:
		out.append([c.x, c.y])
	return out


## Returns null if v is not an Array of valid cells.
static func array_to_cells(v: Variant) -> Variant:
	if not v is Array:
		return null
	var out: Array[Vector2i] = []
	for c: Variant in v:
		if not CellCodec.is_cell(c):
			return null
		out.append(CellCodec.to_cell(c))
	return out
