class_name SitePlacer
extends RefCounted
## Places harbours, wrecks, treasure spots and crate points on a map whose land
## is already painted, and balances the loot so every home dock has a similar
## mean distance to its nearest loot sites (see LootBalancer).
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
const _AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]

var _map: SeaMap
var _rng: SeededRandom
var _balancer: LootBalancer
var _open: Array[Vector2i] = []  # reachable sea outside home waters, row-major
var _open_set: Dictionary = {}
## Loot cells: wrecks, then treasure accesses, then harbour docks. Every move
## keeps them distinct and clear of harbour docks.
var _loot: Array[Vector2i] = []
var _wreck_count: int = 0
var _treasure_count: int = 0
var _treasure_tiles: Array[Vector2i] = []  # candidate sand tiles
var _treasure_access: Array[Vector2i] = []  # parallel: a sea tile beside each
var _treasure_pick: Array[int] = []  # candidate index per treasure spot
var _harbour_docks: Array[Array] = []  # per island index: Array[Vector2i] of dock options (may be empty)
var _harbour_eligible: Array[int] = []  # island indices with at least one option
var _harbour_pick: Array[int] = []  # island index per harbour
## Plain-data record of the last applied move (no Callable: a lambda capturing
## self and stored in self would be a reference cycle and leak the placer).
enum Move { WRECK, TREASURE, HARBOUR }
var _undo_move: int = Move.WRECK
var _undo_index: int = 0  # wreck, treasure or harbour number
var _undo_old_cell: Vector2i = Vector2i.ZERO  # wreck's old tile
var _undo_old_pick: int = 0  # old candidate / island index


## Fills wrecks, treasure_spots, crate_points and island harbour flags/docks.
## `fields` holds one full DistanceField per home dock (slot order). Returns
## false if the terrain cannot host the sites or the loot cannot be balanced.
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
	_collect_treasure_options()
	if _harbour_eligible.size() < harbours or _treasure_tiles.size() < _treasure_count \
			or _open.size() < MIN_OPEN_TILES:
		return false
	var started: bool = false
	for _try: int in LAYOUT_TRIES:
		started = _start_layout(harbours)
		if started:
			break
	if not started or not _balance():
		return false
	var harbour_docks: Array[Vector2i] = []
	for island: int in _harbour_pick:
		harbour_docks.append(_harbour_docks[island][0])
	var treasure_tiles: Array[Vector2i] = []
	var treasure_access: Array[Vector2i] = []
	for i: int in _treasure_pick:
		treasure_tiles.append(_treasure_tiles[i])
		treasure_access.append(_treasure_access[i])
	var wrecks: Array[Vector2i] = _loot.slice(0, _wreck_count)
	SiteWriter.write(_map, _rng, wrecks, pieces, treasure_tiles, treasure_access, _harbour_pick, harbour_docks)
	CratePlacer.place(_map, _rng, _loot, _balancer.field(0))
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


func _collect_treasure_options() -> void:
	for isl: IslandSite in _map.islands:
		for t: Vector2i in isl.tiles:
			if _map.get_kind(t) != TileKind.Kind.SAND:
				continue
			for d: Vector2i in _AROUND:  # orthogonal neighbours come first
				if _open_set.has(t + d):
					_treasure_tiles.append(t)
					_treasure_access.append(t + d)
					break


# --- starting layout ------------------------------------------------------

## Returns false if the random layout puts two loot sites on one tile.
func _start_layout(harbours: int) -> bool:
	_harbour_pick.clear()
	_treasure_pick.clear()
	_loot.clear()
	var order: Array[int] = _harbour_eligible.duplicate()
	_rng.shuffle(order)
	for k: int in harbours:
		_harbour_pick.append(order[k])
	var options: Array[int] = []
	for i: int in _treasure_tiles.size():
		options.append(i)
	_rng.shuffle(options)
	for k: int in _treasure_count:
		_treasure_pick.append(options[k])
	for w: int in _wreck_count:
		_loot.append(_starting_wreck_tile(w % _map.home_docks.size()))
	for i: int in _treasure_pick:
		_loot.append(_treasure_access[i])
	for island: int in _harbour_pick:
		_loot.append(_harbour_docks[island][0])
	return _layout_ok()


## A wreck tile nearer to `dock` than to any other dock, at a middling distance.
func _starting_wreck_tile(dock: int) -> Vector2i:
	var fallback: Vector2i = _open[_rng.randi_range(0, _open.size() - 1)]
	for _i: int in SAMPLE_TRIES:
		var c: Vector2i = _open[_rng.randi_range(0, _open.size() - 1)]
		var mine: float = _balancer.distance(dock, c)
		var nearest: bool = true
		for other: int in _balancer.dock_count():
			if _balancer.distance(other, c) < mine:
				nearest = false
		if nearest and mine >= WRECK_MIN_DISTANCE and mine <= WRECK_MAX_DISTANCE:
			return c
	return fallback


## Loot cells are all different, and no wreck or treasure access is within
## MapRules.LOOT_DOCK_MIN_CHEBYSHEV of a harbour dock (home docks are covered by
## the home waters).
func _layout_ok() -> bool:
	return loot_layout_ok(_loot, _wreck_count + _treasure_count)


## `loot` holds wrecks and treasure accesses first, then harbour docks from index
## `first_dock`. True if all cells differ and no wreck or treasure access is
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


## Applies one random move and records how to revert it (`_undo_*`). Returns
## false (nothing changed) if the move would collide with an existing pick.
func _propose(worst: int) -> bool:
	var roll: float = _rng.randf()
	if roll < 0.7:
		return _move_wreck(worst)
	if roll < 0.85:
		return _move_treasure()
	return _swap_harbour()


## Moves a wreck to the best of a few random tiles: usually the one nearest
## the worst-off dock, otherwise the one farthest from it.
func _move_wreck(worst: int) -> bool:
	var i: int = _rng.randi_range(0, _wreck_count - 1)
	var old: Vector2i = _loot[i]
	var toward: bool = _rng.chance(0.6)
	var best: Vector2i = old
	var best_score: float = INF
	for _s: int in MOVE_SAMPLES:
		var c: Vector2i = _open[_rng.randi_range(0, _open.size() - 1)]
		var d: float = _balancer.distance(worst, c)
		var score: float = d if toward else -d
		if score < best_score:
			best_score = score
			best = c
	_loot[i] = best
	_undo_move = Move.WRECK
	_undo_index = i
	_undo_old_cell = old
	return true


func _move_treasure() -> bool:
	var j: int = _rng.randi_range(0, _treasure_count - 1)
	var old: int = _treasure_pick[j]
	var new: int = _rng.randi_range(0, _treasure_tiles.size() - 1)
	if _treasure_pick.has(new):
		return false
	_treasure_pick[j] = new
	_loot[_wreck_count + j] = _treasure_access[new]
	_undo_move = Move.TREASURE
	_undo_index = j
	_undo_old_pick = old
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
			_loot[_undo_index] = _undo_old_cell
		Move.TREASURE:
			_treasure_pick[_undo_index] = _undo_old_pick
			_loot[_wreck_count + _undo_index] = _treasure_access[_undo_old_pick]
		Move.HARBOUR:
			_harbour_pick[_undo_index] = _undo_old_pick
			_loot[_wreck_count + _treasure_count + _undo_index] = _harbour_docks[_undo_old_pick][0]
