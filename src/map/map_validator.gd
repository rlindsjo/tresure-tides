class_name MapValidator
extends RefCounted
## Checks a SeaMap against the rules in MapRules. Collects every problem
## instead of stopping at the first. Runs one DistanceField per home dock.


static func validate(map: SeaMap) -> MapValidation:
	var result := MapValidation.new()
	var problems: Array[String] = result.problems
	_check_structure(map, problems)
	_check_counts(map, problems)
	var targets: Array[Dictionary] = _targets(map)
	var fields: Array[DistanceField] = []
	for dock: Vector2i in map.home_docks:
		fields.append(DistanceField.from(map, dock))
	if not fields.is_empty():
		_check_reachability(map, fields, targets, problems)
		_check_fairness(map, fields, targets, result)
	return result


## Every cell that must be reachable: {label, cell, loot}. Cells that are not
## sailable are left out (_check_structure already reports them).
static func _targets(map: SeaMap) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in map.home_docks.size():
		_add_target(map, out, "home dock %d" % i, map.home_docks[i], false)
	for c: Vector2i in map.crate_points:
		_add_target(map, out, "crate point", c, false)
	for w: WreckSite in map.wrecks:
		_add_target(map, out, "wreck %d" % w.id, w.tile, true)
	for t: TreasureSite in map.treasure_spots:
		_add_target(map, out, "treasure spot %d access" % t.id, t.access, true)
	for isl: IslandSite in map.islands:
		if isl.harbour:
			_add_target(map, out, "harbour island %d dock" % isl.id, isl.dock, true)
	return out


static func _add_target(map: SeaMap, out: Array[Dictionary], label: String, cell: Vector2i, loot: bool) -> void:
	if map.is_sailable(cell):
		out.append({"label": label, "cell": cell, "loot": loot})


static func _check_structure(map: SeaMap, problems: Array[String]) -> void:
	var want: Vector2i = SeaMap.size_for(map.captain_count)
	if want == Vector2i.ZERO:
		problems.append("unsupported captain count %d" % map.captain_count)
	elif Vector2i(map.width, map.height) != want:
		problems.append("size %dx%d does not match %d captains (expected %dx%d)"
				% [map.width, map.height, map.captain_count, want.x, want.y])
	if map.home_docks.size() != map.captain_count:
		problems.append("%d home docks for %d captains" % [map.home_docks.size(), map.captain_count])
	for i: int in map.home_docks.size():
		_require_sailable(map, "home dock %d" % i, map.home_docks[i], problems)
	for c: Vector2i in map.crate_points:
		_require_sailable(map, "crate point", c, problems)
	for w: WreckSite in map.wrecks:
		_require_sailable(map, "wreck %d tile" % w.id, w.tile, problems)
	for t: TreasureSite in map.treasure_spots:
		_require_sailable(map, "treasure spot %d access tile" % t.id, t.access, problems)
		if map.get_kind(t.tile) != TileKind.Kind.SAND:
			problems.append("treasure spot %d tile %s is not sand" % [t.id, t.tile])
	for isl: IslandSite in map.islands:
		if isl.harbour:
			_require_sailable(map, "harbour island %d dock" % isl.id, isl.dock, problems)
		for tile: Vector2i in isl.tiles:
			if not map.in_bounds(tile) or map.is_sailable(tile):
				problems.append("island %d tile %s is not land" % [isl.id, tile])
	_check_unique_ids(map, problems)


static func _require_sailable(map: SeaMap, label: String, cell: Vector2i, problems: Array[String]) -> void:
	if not map.in_bounds(cell):
		problems.append("%s %s is out of bounds" % [label, cell])
	elif not map.is_sailable(cell):
		problems.append("%s %s is not sea" % [label, cell])


static func _check_unique_ids(map: SeaMap, problems: Array[String]) -> void:
	var island_ids: Array[int] = []
	for isl: IslandSite in map.islands:
		island_ids.append(isl.id)
	var wreck_ids: Array[int] = []
	for w: WreckSite in map.wrecks:
		wreck_ids.append(w.id)
	var treasure_ids: Array[int] = []
	for t: TreasureSite in map.treasure_spots:
		treasure_ids.append(t.id)
	_report_duplicates("island", island_ids, problems)
	_report_duplicates("wreck", wreck_ids, problems)
	_report_duplicates("treasure spot", treasure_ids, problems)


static func _report_duplicates(what: String, ids: Array[int], problems: Array[String]) -> void:
	var seen: Dictionary = {}
	for id: int in ids:
		if seen.has(id):
			if seen[id] == 1:
				problems.append("duplicate %s id %d" % [what, id])
			seen[id] += 1
		else:
			seen[id] = 1


static func _check_counts(map: SeaMap, problems: Array[String]) -> void:
	var harbours: int = 0
	for isl: IslandSite in map.islands:
		if isl.harbour:
			harbours += 1
	var pieces: int = 0
	for w: WreckSite in map.wrecks:
		if w.map_piece:
			pieces += 1
	_check_range("islands", map.islands.size(), MapRules.ISLANDS_MIN, MapRules.ISLANDS_MAX, problems)
	_check_range("harbour islands", harbours, MapRules.HARBOUR_ISLANDS_MIN, MapRules.HARBOUR_ISLANDS_MAX, problems)
	_check_range("wrecks", map.wrecks.size(), MapRules.WRECKS_MIN, MapRules.WRECKS_MAX, problems)
	_check_range("treasure spots (wrecks with a map piece: %d)" % pieces, map.treasure_spots.size(),
			pieces + MapRules.TREASURE_EXTRA_MIN, pieces + MapRules.TREASURE_EXTRA_MAX, problems)
	_check_range("crate points", map.crate_points.size(), MapRules.CRATE_POINTS_MIN, MapRules.CRATE_POINTS_MAX, problems)


static func _check_range(what: String, count: int, lo: int, hi: int, problems: Array[String]) -> void:
	if count < lo or count > hi:
		problems.append("%d %s, expected %d to %d" % [count, what, lo, hi])


static func _check_reachability(map: SeaMap, fields: Array[DistanceField], targets: Array[Dictionary], problems: Array[String]) -> void:
	var from0: DistanceField = fields[0]
	if not map.is_sailable(map.home_docks[0]):
		return  # already reported; everything would look unreachable
	for t: Dictionary in targets:
		if not from0.is_reachable(t["cell"]):
			problems.append("%s %s is not reachable from home dock 0" % [t["label"], t["cell"]])
	for isl: IslandSite in map.islands:
		if not isl.harbour and not _touches_reachable_sea(isl, from0):
			problems.append("island %d has no reachable sea tile beside it" % isl.id)


static func _touches_reachable_sea(isl: IslandSite, field: DistanceField) -> bool:
	for tile: Vector2i in isl.tiles:
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				if field.is_reachable(tile + Vector2i(dx, dy)):
					return true
	return false


static func _check_fairness(map: SeaMap, fields: Array[DistanceField], targets: Array[Dictionary], result: MapValidation) -> void:
	var loot: Array[Vector2i] = []
	for t: Dictionary in targets:
		if t["loot"]:
			loot.append(t["cell"])
	if loot.is_empty():
		return  # the count checks report missing loot
	var lo: float = INF
	var hi: float = 0.0
	for i: int in fields.size():
		var mean: float = _mean_nearest(fields[i], loot)
		result.fairness_means.append(mean)
		if mean == INF:
			result.problems.append("home dock %d cannot reach any loot site" % i)
		else:
			lo = minf(lo, mean)
			hi = maxf(hi, mean)
	if lo != INF and hi > lo * MapRules.FAIRNESS_MAX_RATIO + MapRules.FAIRNESS_EPSILON:
		result.problems.append("unfair: loot distance means range from %.2f to %.2f (limit ratio %.2f)"
				% [lo, hi, MapRules.FAIRNESS_MAX_RATIO])


## Mean distance to the nearest FAIRNESS_NEAREST_SITES reachable sites (all
## of them if fewer). INF if none is reachable.
static func _mean_nearest(field: DistanceField, loot: Array[Vector2i]) -> float:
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
