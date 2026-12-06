class_name MapValidator
extends RefCounted
## Checks a SeaMap against the rules in MapRules. Collects every problem
## instead of stopping at the first. Runs one DistanceField per home dock.


## A named tile of the map. `must_reach` marks sea tiles that need a route
## from home dock 0 (everything except land tiles). `landing` marks the sea
## cell a site is worked from (wreck, beach crate, treasure access): those are
## checked by the shared-landing rule instead of the distinct-tile rule.
class SiteCell extends RefCounted:
	var label: String
	var cell: Vector2i
	var must_reach: bool
	var landing: bool

	func _init(l: String, c: Vector2i, reach: bool = true, is_landing: bool = false) -> void:
		label = l
		cell = c
		must_reach = reach
		landing = is_landing


static func validate(map: SeaMap) -> MapValidation:
	var result := MapValidation.new()
	var problems: Array[String] = result.problems
	if map.tiles.size() != map.width * map.height:
		problems.append("tile data has %d entries for a %dx%d map" % [map.tiles.size(), map.width, map.height])
		return result
	var sites: Array[SiteCell] = _all_site_cells(map)
	_check_structure(map, sites, problems)
	_check_counts(map, problems)
	if map.home_docks.is_empty():
		return result
	var dock0: DistanceField = DistanceField.from(map, map.home_docks[0])
	_check_reachability(map, dock0, sites, problems)
	var loot: Array[Vector2i] = MapFairness.loot_sites(map)
	if not loot.is_empty():  # the count checks report missing loot
		result.fairness_means = MapFairness.loot_means(map, loot, dock0)
		problems.append_array(MapFairness.problems(result.fairness_means))
	return result


static func _check_structure(map: SeaMap, sites: Array[SiteCell], problems: Array[String]) -> void:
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
		_require_sailable(map, "fish point", c, problems)
	_check_beach_sites(map, problems)
	for isl: IslandSite in map.islands:
		if isl.harbour:
			_require_sailable(map, "harbour island %d dock" % isl.id, isl.dock, problems)
		for tile: Vector2i in isl.tiles:
			if not map.in_bounds(tile) or map.is_sailable(tile):
				problems.append("island %d tile %s is not land" % [isl.id, tile])
	_check_unique_ids(map, problems)
	_check_adjacency(map, problems)
	_check_home_corners(map, problems)
	_check_loot_clear_of_docks(map, problems)
	_check_distinct_tiles(map, sites, problems)
	_check_shared_landings(map, sites, problems)


## Wrecks, beach crates and treasure: land tile, landing cell and walk.
static func _check_beach_sites(map: SeaMap, problems: Array[String]) -> void:
	var land: Dictionary = LandPath.land_tiles(map)
	for w: WreckSite in map.wrecks:
		_require_sailable(map, "wreck %d landing" % w.id, w.landing, problems)
		if map.get_kind(w.tile) != TileKind.Kind.SAND:
			problems.append("wreck %d tile %s is not sand" % [w.id, w.tile])
		elif not _orthogonal(w.tile, w.landing):
			problems.append("wreck %d landing %s is not beside its tile %s" % [w.id, w.landing, w.tile])
	for b: BeachCrateSite in map.beach_crates:
		_require_sailable(map, "beach crate %d landing" % b.id, b.landing, problems)
		if map.get_kind(b.tile) != TileKind.Kind.SAND:
			problems.append("beach crate %d tile %s is not sand" % [b.id, b.tile])
		elif not land.has(b.tile):
			problems.append("beach crate %d tile %s is not on an island" % [b.id, b.tile])
		if not _orthogonal(b.tile, b.landing):
			problems.append("beach crate %d landing %s is not beside its tile %s" % [b.id, b.landing, b.tile])
	for t: TreasureSite in map.treasure_spots:
		_require_sailable(map, "treasure spot %d access tile" % t.id, t.access, problems)
		var kind: int = map.get_kind(t.tile)
		if kind != TileKind.Kind.SAND and kind != TileKind.Kind.GRASS:
			problems.append("treasure spot %d tile %s is not sand or grass" % [t.id, t.tile])
		if map.get_kind(t.beach) != TileKind.Kind.SAND:
			problems.append("treasure spot %d beach %s is not sand" % [t.id, t.beach])
		elif not _orthogonal(t.beach, t.access):
			problems.append("treasure spot %d access %s is not beside its beach %s" % [t.id, t.access, t.beach])
		var walk: int = LandPath.walk_tiles(map, t.beach, t.tile, land)
		if walk < 0:
			problems.append("treasure spot %d tile %s cannot be walked to from beach %s" % [t.id, t.tile, t.beach])
		elif walk != t.walk_tiles:
			problems.append("treasure spot %d walk_tiles is %d but the land path is %d" % [t.id, t.walk_tiles, walk])
		if walk > MapRules.TREASURE_MAX_WALK:
			problems.append("treasure spot %d is %d steps inland, at most %d allowed"
					% [t.id, walk, MapRules.TREASURE_MAX_WALK])


static func _orthogonal(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1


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
	var crate_ids: Array[int] = []
	for b: BeachCrateSite in map.beach_crates:
		crate_ids.append(b.id)
	_report_duplicates("island", island_ids, problems)
	_report_duplicates("wreck", wreck_ids, problems)
	_report_duplicates("treasure spot", treasure_ids, problems)
	_report_duplicates("beach crate", crate_ids, problems)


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
	_check_range("fish points", map.crate_points.size(), MapRules.FISH_POINTS_MIN, MapRules.FISH_POINTS_MAX, problems)
	_check_range("beach crates", map.beach_crates.size(), MapRules.BEACH_CRATES_MIN, MapRules.BEACH_CRATES_MAX, problems)


static func _check_range(what: String, count: int, lo: int, hi: int, problems: Array[String]) -> void:
	if count < lo or count > hi:
		problems.append("%d %s, expected %d to %d" % [count, what, lo, hi])


static func _check_reachability(map: SeaMap, from0: DistanceField, sites: Array[SiteCell], problems: Array[String]) -> void:
	if not map.is_sailable(map.home_docks[0]):
		return  # already reported; everything would look unreachable
	for t: SiteCell in sites:
		if t.must_reach and map.is_sailable(t.cell) and not from0.is_reachable(t.cell):
			problems.append("%s %s is not reachable from home dock 0" % [t.label, t.cell])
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


static func _adjacent(a: Vector2i, b: Vector2i) -> bool:
	return a != b and absi(a.x - b.x) <= 1 and absi(a.y - b.y) <= 1


static func _check_adjacency(map: SeaMap, problems: Array[String]) -> void:
	for isl: IslandSite in map.islands:
		if isl.tiles.is_empty():
			problems.append("island %d has no tiles" % isl.id)
		elif isl.harbour and not _touches_any(isl, isl.dock):
			problems.append("harbour island %d dock %s is not beside the island" % [isl.id, isl.dock])


static func _touches_any(isl: IslandSite, cell: Vector2i) -> bool:
	for tile: Vector2i in isl.tiles:
		if _adjacent(tile, cell):
			return true
	return false


## Wreck and treasure landings must keep MapRules.LOOT_DOCK_MIN_CHEBYSHEV from
## every home dock and harbour island dock; beach-crate landings and fish
## points from every home dock.
static func _check_loot_clear_of_docks(map: SeaMap, problems: Array[String]) -> void:
	var docks: Array[SiteCell] = []
	for i: int in map.home_docks.size():
		docks.append(SiteCell.new("home dock %d" % i, map.home_docks[i]))
	for isl: IslandSite in map.islands:
		if isl.harbour:
			docks.append(SiteCell.new("harbour island %d dock" % isl.id, isl.dock))
	var loot: Array[SiteCell] = []
	for w: WreckSite in map.wrecks:
		loot.append(SiteCell.new("wreck %d landing" % w.id, w.landing))
	for t: TreasureSite in map.treasure_spots:
		loot.append(SiteCell.new("treasure spot %d access" % t.id, t.access))
	for l: SiteCell in loot:
		for d: SiteCell in docks:
			if maxi(absi(l.cell.x - d.cell.x), absi(l.cell.y - d.cell.y)) < MapRules.LOOT_DOCK_MIN_CHEBYSHEV:
				problems.append("%s %s is too close to %s %s" % [l.label, l.cell, d.label, d.cell])
	var near_home: Array[SiteCell] = []
	for b: BeachCrateSite in map.beach_crates:
		near_home.append(SiteCell.new("beach crate %d landing" % b.id, b.landing))
	for c: Vector2i in map.crate_points:
		near_home.append(SiteCell.new("fish point", c))
	for l: SiteCell in near_home:
		for i: int in map.home_docks.size():
			var d: Vector2i = map.home_docks[i]
			if maxi(absi(l.cell.x - d.x), absi(l.cell.y - d.y)) < MapRules.LOOT_DOCK_MIN_CHEBYSHEV:
				problems.append("%s %s is too close to home dock %d %s" % [l.label, l.cell, i, d])


## Home dock i must sit in its slot's corner quadrant: 0 top-left, 1 top-right,
## 2 bottom-right, 3 bottom-left.
static func _check_home_corners(map: SeaMap, problems: Array[String]) -> void:
	for i: int in mini(map.home_docks.size(), 4):
		var d: Vector2i = map.home_docks[i]
		var want_right: bool = i == 1 or i == 2
		var want_bottom: bool = i == 2 or i == 3
		var is_right: bool = d.x * 2 >= map.width
		var is_bottom: bool = d.y * 2 >= map.height
		if want_right != is_right or want_bottom != is_bottom:
			problems.append("home dock %d %s is not in its corner quadrant" % [i, d])


## Home docks, harbour docks, fish points and the land tiles of wrecks, beach
## crates and treasure must all be different tiles; island tiles belong to one
## island only. Landing cells have their own rule (`_check_shared_landings`).
static func _check_distinct_tiles(map: SeaMap, sites: Array[SiteCell], problems: Array[String]) -> void:
	var owners: Dictionary = {}
	for t: SiteCell in sites:
		if not t.landing:
			_claim(owners, t.cell, t.label, problems)
	var land: Dictionary = {}
	for isl: IslandSite in map.islands:
		for tile: Vector2i in isl.tiles:
			_claim(land, tile, "island %d" % isl.id, problems, "tile %s is in both %%s and %%s" % tile)


## No two landing cells are equal, and none equals a fish point, home dock or
## harbour dock, so one stopped ship never has two sites.
static func _check_shared_landings(map: SeaMap, sites: Array[SiteCell], problems: Array[String]) -> void:
	var others: Dictionary = {}  # sea cells that are not landings
	for t: SiteCell in sites:
		if not t.landing and t.must_reach:
			others[t.cell] = t.label
	var landings: Dictionary = {}
	for t: SiteCell in sites:
		if not t.landing:
			continue
		if landings.has(t.cell):
			problems.append("%s and %s share landing %s" % [landings[t.cell], t.label, t.cell])
		elif others.has(t.cell):
			problems.append("%s and %s share landing %s" % [others[t.cell], t.label, t.cell])
		else:
			landings[t.cell] = t.label


static func _claim(owners: Dictionary, cell: Vector2i, label: String, problems: Array[String], fmt: String = "") -> void:
	if owners.has(cell):
		if fmt.is_empty():
			problems.append("%s and %s share tile %s" % [owners[cell], label, cell])
		else:
			problems.append(fmt % [owners[cell], label])
	else:
		owners[cell] = label


## Every site tile, sailable or not, in a stable order.
static func _all_site_cells(map: SeaMap) -> Array[SiteCell]:
	var out: Array[SiteCell] = []
	for i: int in map.home_docks.size():
		out.append(SiteCell.new("home dock %d" % i, map.home_docks[i]))
	for i: int in map.crate_points.size():
		out.append(SiteCell.new("fish point %d" % i, map.crate_points[i]))
	for w: WreckSite in map.wrecks:
		out.append(SiteCell.new("wreck %d landing" % w.id, w.landing, true, true))
		out.append(SiteCell.new("wreck %d tile" % w.id, w.tile, false))
	for b: BeachCrateSite in map.beach_crates:
		out.append(SiteCell.new("beach crate %d landing" % b.id, b.landing, true, true))
		out.append(SiteCell.new("beach crate %d tile" % b.id, b.tile, false))
	for t: TreasureSite in map.treasure_spots:
		out.append(SiteCell.new("treasure spot %d access" % t.id, t.access, true, true))
		out.append(SiteCell.new("treasure spot %d tile" % t.id, t.tile, false))
	for isl: IslandSite in map.islands:
		if isl.harbour:
			out.append(SiteCell.new("harbour island %d dock" % isl.id, isl.dock))
	return out
