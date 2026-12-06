class_name SitePlacer
extends RefCounted
## Places harbours, wrecks, treasure spots, beach crates and fish points on a
## map whose land is already painted, and balances the loot so every home dock
## has a similar mean distance to its nearest loot sites (see LootBalancer).
##
## Wrecks lie on beach tiles and are worked from the sea cell beside them (the
## landing, see BeachScan). Treasure may lie inland (TreasureOptions) and is
## worked from the landing of its nearest free beach. The balancing loot cells
## are landings.
##
## Approach: pick a random but evenly spread starting layout (wrecks dealt
## round-robin to the docks that are nearest to them), then hill-climb: move
## one wreck, treasure spot or harbour at a time, aimed at the worst-off dock,
## keeping every change that does not make the ratio worse. Fields are fixed
## by the terrain, so each try is a few table lookups.

const CLIMB_STEPS: int = 400
## Stop climbing at this ratio; MapRules.FAIRNESS_MAX_RATIO is the hard limit.
const GOOD_RATIO: float = 1.08
const WRECK_MIN_DISTANCE: float = 6.0
const WRECK_MAX_DISTANCE: float = 26.0
const SAMPLE_TRIES: int = 30
const MOVE_SAMPLES: int = 6
const LAYOUT_TRIES: int = 20
const MIN_OPEN_TILES: int = 200
const NO_CELL: Vector2i = Vector2i(-1, -1)
## Neighbour order for harbour dock options (orthogonal ones come first).
const _AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]

var _map: SeaMap
var _rng: SeededRandom
var _balancer: LootBalancer
var _open: Array[Vector2i] = []  # reachable sea outside home waters, row-major
var _open_set: Dictionary = {}
var _land: Dictionary = {}
var _scan: BeachScan
var _treasure: TreasureOptions
## Loot cells (landings): wrecks, then treasure, then harbour docks. Every move
## keeps them distinct and clear of harbour docks.
var _loot: Array[Vector2i] = []
var _wreck_count: int = 0
var _treasure_count: int = 0
var _wreck_beach: Array[int] = []  # beach index per wreck
var _treasure_pick: Array[int] = []  # candidate index (TreasureOptions) per treasure spot
var _treasure_beach: Array[int] = []  # beach index per treasure spot
var _harbour_docks: Array[Array] = []  # per island index: Array[Vector2i] of dock options (may be empty)
var _harbour_eligible: Array[int] = []  # island indices with at least one option
var _harbour_pick: Array[int] = []  # island index per harbour
## Plain-data record of the last applied move (no Callable: a lambda capturing
## self and stored in self would be a reference cycle and leak the placer).
enum Move { WRECK, TREASURE, HARBOUR }
var _undo_move: int = Move.WRECK
var _undo_index: int = 0  # wreck, treasure or harbour number
var _undo_old_pick: int = 0  # old beach (wreck), candidate (treasure) or island index (harbour)
var _undo_old_beach: int = 0  # treasure's old beach


## Fills wrecks, treasure_spots, beach_crates, crate_points (fish) and island
## harbour flags/docks. `fields` holds one full DistanceField per home dock
## (slot order). Returns false if the terrain cannot host the sites or the
## loot cannot be balanced.
static func place(map: SeaMap, rng: SeededRandom, fields: Array[DistanceField]) -> bool:
	var p := SitePlacer.new()
	p._map = map
	p._rng = rng
	p._balancer = LootBalancer.new(fields)
	return p._run()


func _run() -> bool:
	_collect_open_sea()
	_collect_harbour_options()
	var harbours: int = _rng.randi_range(MapRules.HARBOUR_ISLANDS_MIN, MapRules.HARBOUR_ISLANDS_MAX)
	_wreck_count = _rng.randi_range(MapRules.WRECKS_MIN, MapRules.WRECKS_MAX)
	var pieces: int = clampi(roundi(_wreck_count / 3.0) + _rng.randi_range(-1, 1), 1, _wreck_count)
	_treasure_count = pieces + _rng.randi_range(MapRules.TREASURE_EXTRA_MIN, MapRules.TREASURE_EXTRA_MAX)
	_collect_land_options()
	if _harbour_eligible.size() < harbours or _treasure.tiles.size() < _treasure_count \
			or _open.size() < MIN_OPEN_TILES \
			or _scan.tiles.size() < _wreck_count + _treasure_count + MapRules.BEACH_CRATES_MIN:
		return false
	var started: bool = false
	for _try: int in LAYOUT_TRIES:
		started = _start_layout(harbours)
		if started:
			break
	if not started or not _balance():
		return false
	_repick_treasure_beaches()
	var harbour_docks: Array[Vector2i] = []
	for island: int in _harbour_pick:
		harbour_docks.append(_harbour_docks[island][0])
	var wreck_tiles: Array[Vector2i] = []
	var wreck_landings: Array[Vector2i] = []
	var used_tiles: Array[Vector2i] = []
	for b: int in _wreck_beach:
		wreck_tiles.append(_scan.tiles[b])
		wreck_landings.append(_scan.landings[b])
	used_tiles.append_array(wreck_tiles)
	var treasure: Array[TreasureSite] = []
	for j: int in _treasure_count:
		var site := TreasureSite.new()
		site.tile = _treasure.tiles[_treasure_pick[j]]
		site.beach = _scan.tiles[_treasure_beach[j]]
		site.access = _scan.landings[_treasure_beach[j]]
		site.walk_tiles = LandPath.walk_tiles(_map, site.beach, site.tile, _land)
		treasure.append(site)
		used_tiles.append(site.tile)
	SiteWriter.write(_map, _rng, wreck_tiles, wreck_landings, pieces, treasure, _harbour_pick, harbour_docks)
	CratePlacer.place(_map, _rng, _loot, used_tiles, _scan, _balancer.field(0))
	return true


# --- candidate collection -------------------------------------------------

func _collect_open_sea() -> void:
	var limit: int = HomePlacer.HOME_RADIUS * HomePlacer.HOME_RADIUS
	for y: int in range(1, _map.height - 1):
		for x: int in range(1, _map.width - 1):
			var c := Vector2i(x, y)
			if not _map.is_sailable(c) or _balancer.distance(0, c) == INF:
				continue
			var home: bool = false
			for dock: Vector2i in _map.home_docks:
				if (c - dock).length_squared() <= limit:
					home = true
			if not home:
				_open.append(c)
				_open_set[c] = true


## Open sea tiles beside each island (orthogonal ones if any), shuffled.
func _collect_harbour_options() -> void:
	for i: int in _map.islands.size():
		var ortho: Array[Vector2i] = []
		var diag: Array[Vector2i] = []
		for t: Vector2i in _map.islands[i].tiles:
			for d: Vector2i in _AROUND:
				var n: Vector2i = t + d
				if not _open_set.has(n) or ortho.has(n) or diag.has(n):
					continue
				if d.x == 0 or d.y == 0:
					ortho.append(n)
				else:
					diag.append(n)
		var options: Array[Vector2i] = ortho if not ortho.is_empty() else diag
		_rng.shuffle(options)
		_harbour_docks.append(options)
		if not options.is_empty():
			_harbour_eligible.append(i)


func _collect_land_options() -> void:
	_land = LandPath.land_tiles(_map)
	_scan = BeachScan.scan(_map, _open_set)
	_treasure = TreasureOptions.build(_map, _scan, _land)


# --- starting layout ------------------------------------------------------

## Returns false if the random layout puts two loot sites on one cell or tile,
## or a treasure spot finds no free beach.
func _start_layout(harbours: int) -> bool:
	_harbour_pick.clear()
	_treasure_pick.clear()
	_treasure_beach.clear()
	_wreck_beach.clear()
	_loot.clear()
	var order: Array[int] = _harbour_eligible.duplicate()
	_rng.shuffle(order)
	for k: int in harbours:
		_harbour_pick.append(order[k])
	var options: Array[int] = []
	for i: int in _treasure.tiles.size():
		options.append(i)
	_rng.shuffle(options)
	for k: int in _treasure_count:
		_treasure_pick.append(options[k])
		_treasure_beach.append(-1)
	for w: int in _wreck_count:
		var beach: int = _starting_wreck_beach(w % _map.home_docks.size())
		_wreck_beach.append(beach)
		_loot.append(_scan.landings[beach])
	for _j: int in _treasure_count:
		_loot.append(NO_CELL)
	for island: int in _harbour_pick:
		_loot.append(_harbour_docks[island][0])
	for j: int in _treasure_count:
		var k: int = _free_beach(j, _treasure_pick[j])
		if k < 0:
			return false
		_treasure_beach[j] = _treasure.beaches[_treasure_pick[j]][k]
		_loot[_wreck_count + j] = _scan.landings[_treasure_beach[j]]
	return _layout_ok()


## A beach whose landing is nearer to `dock` than to any other dock, at a
## middling distance.
func _starting_wreck_beach(dock: int) -> int:
	var fallback: int = _rng.randi_range(0, _scan.tiles.size() - 1)
	for _i: int in SAMPLE_TRIES:
		var b: int = _rng.randi_range(0, _scan.tiles.size() - 1)
		var c: Vector2i = _scan.landings[b]
		var mine: float = _balancer.distance(dock, c)
		var nearest: bool = true
		for other: int in _balancer.dock_count():
			if _balancer.distance(other, c) < mine:
				nearest = false
		if nearest and mine >= WRECK_MIN_DISTANCE and mine <= WRECK_MAX_DISTANCE:
			return b
	return fallback


## Position in the candidate's beach list of the nearest beach that is free for
## treasure spot `j` (see TreasureOptions.nearest_free), or -1.
func _free_beach(j: int, candidate: int) -> int:
	var slot: int = _wreck_count + j
	var taken: Dictionary = {}
	for i: int in _loot.size():
		if i != slot:
			taken[_loot[i]] = true
	var docks: Array[Vector2i] = _loot.slice(_wreck_count + _treasure_count)
	return TreasureOptions.nearest_free(_treasure.beaches[candidate], _scan, taken, docks)


## Loot cells are all different, no wreck or treasure landing is within
## MapRules.LOOT_DOCK_MIN_CHEBYSHEV of a harbour dock (home docks are covered by
## the home waters), and no treasure tile is a wreck tile.
func _layout_ok() -> bool:
	if not loot_layout_ok(_loot, _wreck_count + _treasure_count):
		return false
	var wreck_tiles: Dictionary = {}
	for b: int in _wreck_beach:
		wreck_tiles[_scan.tiles[b]] = true
	for c: int in _treasure_pick:
		if wreck_tiles.has(_treasure.tiles[c]):
			return false
	return true


## `loot` holds wreck and treasure landings first, then harbour docks from index
## `first_dock`. True if all cells differ and no wreck or treasure landing is
## within MapRules.LOOT_DOCK_MIN_CHEBYSHEV of a harbour dock.
static func loot_layout_ok(loot: Array[Vector2i], first_dock: int) -> bool:
	var seen: Dictionary = {}
	for c: Vector2i in loot:
		seen[c] = true
	if seen.size() != loot.size():
		return false
	for h: int in range(first_dock, loot.size()):
		for i: int in first_dock:
			var d: Vector2i = loot[h] - loot[i]
			if maxi(absi(d.x), absi(d.y)) < MapRules.LOOT_DOCK_MIN_CHEBYSHEV:
				return false
	return true


# --- balancing ------------------------------------------------------------

func _balance() -> bool:
	var m: Array[float] = _balancer.means(_loot)
	var current: float = LootBalancer.ratio_of(m)
	for _step: int in CLIMB_STEPS:
		if current <= GOOD_RATIO:
			break
		if not _propose(LootBalancer.index_of_extreme(m, true)):
			continue
		var trial_means: Array[float] = _balancer.means(_loot)
		var trial: float = LootBalancer.ratio_of(trial_means)
		if trial <= current and _layout_ok():
			current = trial
			m = trial_means
		else:
			_revert()
	return current <= MapRules.FAIRNESS_MAX_RATIO - 1e-6


## After the climb, gives every treasure spot (in order) the nearest free beach
## for its tile as the spec says. The result is kept only if the layout is still
## valid and the loot still fair; otherwise the old beaches stay. Returns true
## if the re-picked layout was kept.
func _repick_treasure_beaches() -> bool:
	var old_beach: Array[int] = _treasure_beach.duplicate()
	var old_loot: Array[Vector2i] = _loot.duplicate()
	for j: int in _treasure_count:
		var k: int = _free_beach(j, _treasure_pick[j])
		if k >= 0:
			_treasure_beach[j] = _treasure.beaches[_treasure_pick[j]][k]
			_loot[_wreck_count + j] = _scan.landings[_treasure_beach[j]]
	var fair: bool = LootBalancer.ratio_of(_balancer.means(_loot)) <= MapRules.FAIRNESS_MAX_RATIO - 1e-6
	if _layout_ok() and fair:
		return true
	_treasure_beach = old_beach
	_loot = old_loot
	return false


## Applies one random move and records how to revert it (`_undo_*`). Returns
## false (nothing changed) if the move would collide with an existing pick.
func _propose(worst: int) -> bool:
	var roll: float = _rng.randf()
	if roll < 0.7:
		return _move_wreck(worst)
	if roll < 0.85:
		return _move_treasure()
	return _swap_harbour()


## Moves a wreck to the best of a few random beaches: usually the one whose
## landing is nearest the worst-off dock, otherwise the one farthest from it.
func _move_wreck(worst: int) -> bool:
	var i: int = _rng.randi_range(0, _wreck_count - 1)
	var old: int = _wreck_beach[i]
	var toward: bool = _rng.chance(0.6)
	var best: int = old
	var best_score: float = INF
	for _s: int in MOVE_SAMPLES:
		var b: int = _rng.randi_range(0, _scan.tiles.size() - 1)
		var d: float = _balancer.distance(worst, _scan.landings[b])
		var score: float = d if toward else -d
		if score < best_score:
			best_score = score
			best = b
	_wreck_beach[i] = best
	_loot[i] = _scan.landings[best]
	_undo_move = Move.WRECK
	_undo_index = i
	_undo_old_pick = old
	return true


func _move_treasure() -> bool:
	var j: int = _rng.randi_range(0, _treasure_count - 1)
	var old: int = _treasure_pick[j]
	var new: int = _rng.randi_range(0, _treasure.tiles.size() - 1)
	if _treasure_pick.has(new):
		return false
	var k: int = _free_beach(j, new)
	if k < 0:
		return false
	_undo_move = Move.TREASURE
	_undo_index = j
	_undo_old_pick = old
	_undo_old_beach = _treasure_beach[j]
	_treasure_pick[j] = new
	_treasure_beach[j] = _treasure.beaches[new][k]
	_loot[_wreck_count + j] = _scan.landings[_treasure_beach[j]]
	return true


func _swap_harbour() -> bool:
	var k: int = _rng.randi_range(0, _harbour_pick.size() - 1)
	var old: int = _harbour_pick[k]
	var new: int = _harbour_eligible[_rng.randi_range(0, _harbour_eligible.size() - 1)]
	if _harbour_pick.has(new):
		return false
	_harbour_pick[k] = new
	var slot: int = _wreck_count + _treasure_count + k
	_loot[slot] = _harbour_docks[new][0]
	_undo_move = Move.HARBOUR
	_undo_index = k
	_undo_old_pick = old
	return true


## Puts back what the last successful `_propose` changed.
func _revert() -> void:
	match _undo_move:
		Move.WRECK:
			_wreck_beach[_undo_index] = _undo_old_pick
			_loot[_undo_index] = _scan.landings[_undo_old_pick]
		Move.TREASURE:
			_treasure_pick[_undo_index] = _undo_old_pick
			_treasure_beach[_undo_index] = _undo_old_beach
			_loot[_wreck_count + _undo_index] = _scan.landings[_undo_old_beach]
		Move.HARBOUR:
			_harbour_pick[_undo_index] = _undo_old_pick
			_loot[_wreck_count + _treasure_count + _undo_index] = _harbour_docks[_undo_old_pick][0]
