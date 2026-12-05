class_name LootBalancer
extends RefCounted
## Scores a set of loot cells the way MapFairness does (each home dock's mean
## distance to its nearest sites), but from precomputed full distance fields,
## so the site placer can try many arrangements cheaply.

var _fields: Array[DistanceField] = []


func _init(fields: Array[DistanceField]) -> void:
	_fields = fields


func dock_count() -> int:
	return _fields.size()


func distance(dock: int, cell: Vector2i) -> float:
	return _fields[dock].distance_to(cell)


## Per dock: mean distance to the nearest FAIRNESS_NEAREST_SITES cells of
## `loot` (INF if a dock reaches none).
func means(loot: Array[Vector2i]) -> Array[float]:
	var out: Array[float] = []
	var dists: PackedFloat64Array = PackedFloat64Array()
	dists.resize(loot.size())
	for d: int in _fields.size():
		for i: int in loot.size():
			dists[i] = _fields[d].distance_to(loot[i])
		dists.sort()
		var n: int = mini(MapRules.FAIRNESS_NEAREST_SITES, loot.size())
		var total: float = 0.0
		for i: int in n:
			total += dists[i]
		out.append(total / n if n > 0 else INF)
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
