class_name LootBalancer
extends RefCounted
## Scores a set of loot cells with MapFairness (each home dock's mean
## distance to its nearest sites), but from precomputed full distance fields,
## so the site placer can try many arrangements cheaply.

var _fields: Array[DistanceField] = []


func _init(fields: Array[DistanceField]) -> void:
	_fields = fields


func dock_count() -> int:
	return _fields.size()


func field(dock: int) -> DistanceField:
	return _fields[dock]


func distance(dock: int, cell: Vector2i) -> float:
	return _fields[dock].distance_to(cell)


## Per dock: MapFairness.mean_nearest of `loot` (INF if a dock reaches none).
func means(loot: Array[Vector2i]) -> Array[float]:
	var out: Array[float] = []
	for field: DistanceField in _fields:
		out.append(MapFairness.mean_nearest(field, loot))
	return out


## Largest mean over smallest mean (INF when any is INF or the set is empty).
static func ratio_of(m: Array[float]) -> float:
	if m.is_empty():
		return INF
	var lo: float = INF
	var hi: float = 0.0
	for v: float in m:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	if hi == INF or lo <= 0.0:
		return INF
	return hi / lo


## Index of the largest (worst off) or smallest (best off) value; first on ties.
static func index_of_extreme(m: Array[float], largest: bool) -> int:
	var best: int = 0
	for i: int in m.size():
		if (largest and m[i] > m[best]) or (not largest and m[i] < m[best]):
			best = i
	return best
