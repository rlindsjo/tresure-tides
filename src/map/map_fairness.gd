class_name MapFairness
extends RefCounted
## Loot fairness between home docks: each dock's mean sea distance to its
## nearest loot sites. Used by MapValidator and reusable by the generator/AI.


## Loot cells: wreck landing cells, treasure landing cells and harbour island
## docks that are sailable, in a stable order. Beach crates and fish are not
## counted.
static func loot_sites(map: SeaMap) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for w: WreckSite in map.wrecks:
		if Passability.is_open(map, w.landing):
			out.append(w.landing)
	for t: TreasureSite in map.treasure_spots:
		if Passability.is_open(map, t.access):
			out.append(t.access)
	for isl: IslandSite in map.islands:
		if isl.harbour and Passability.is_open(map, isl.dock):
			out.append(isl.dock)
	return out


## Per home dock (slot order): mean distance to the nearest
## FAIRNESS_NEAREST_SITES loot sites (all of them if fewer). INF if the dock
## reaches none. `first_field` may be a full field for dock 0 to reuse.
static func loot_means(map: SeaMap, loot: Array[Vector2i], first_field: DistanceField = null) -> Array[float]:
	var means: Array[float] = []
	for i: int in map.home_docks.size():
		var field: DistanceField
		if i == 0 and first_field != null:
			field = first_field
		else:
			field = DistanceField.from_until(map, map.home_docks[i], loot, MapRules.FAIRNESS_NEAREST_SITES)
		means.append(mean_nearest(field, loot))
	return means


## Problem strings for a set of means: docks reaching no loot, and a too wide
## spread between the finite means. Empty when fair.
static func problems(means: Array[float]) -> Array[String]:
	var out: Array[String] = []
	var lo: float = INF
	var hi: float = 0.0
	for i: int in means.size():
		if means[i] == INF:
			out.append("home dock %d cannot reach any loot site" % i)
		else:
			lo = minf(lo, means[i])
			hi = maxf(hi, means[i])
	if lo != INF and hi > lo * MapRules.FAIRNESS_MAX_RATIO + MapRules.FAIRNESS_EPSILON:
		out.append("unfair: loot distance means range from %.2f to %.2f (limit ratio %.2f)"
				% [lo, hi, MapRules.FAIRNESS_MAX_RATIO])
	return out


## Mean distance from `field`'s origin to the nearest FAIRNESS_NEAREST_SITES
## cells of `loot` (all of them if fewer); INF if none is reachable.
static func mean_nearest(field: DistanceField, loot: Array[Vector2i]) -> float:
	var dists: Array[float] = []
	for c: Vector2i in loot:
		var d: float = field.distance_to(c)
		if d != INF:
			dists.append(d)
	if dists.is_empty():
		return INF
	dists.sort()
	var n: int = mini(MapRules.FAIRNESS_NEAREST_SITES, dists.size())
	var total: float = 0.0
	for i: int in n:
		total += dists[i]
	return total / n
