class_name DistanceField
extends RefCounted
## Sailing distance from one origin cell to every open cell (Passability;
## Dijkstra with a binary heap). Orthogonal step 1.0, diagonal 1.41421356, no
## corner cutting (same rule as NavGrid). A dock cell ends a path: it is entered
## from an approach cell, and an origin dock leaves to one, never across.
##
## Heap ties are broken by cell index, which fixes the expansion order so runs
## are repeatable; the resulting distances do not depend on that order.
##
## Internally the grid is padded with a 1-cell land border so neighbour reads
## need no bounds checks; cells are addressed by flat index with precomputed offsets.

const DIAGONAL_COST: float = 1.41421356

var _width: int = 0
var _height: int = 0
var _padded_width: int = 0
var _dist: PackedFloat64Array = PackedFloat64Array()  # padded layout
var _virtual: Dictionary = {}  # dock cell -> approach cells, see add_virtual_dock


static func from(map: SeaMap, origin: Vector2i) -> DistanceField:
	var f := DistanceField.new()
	f._width = map.width
	f._height = map.height
	f._padded_width = map.width + 2
	f._dist.resize(f._padded_width * (map.height + 2))
	f._dist.fill(INF)
	if map.is_sailable(origin):
		f._run(map, origin, PackedByteArray(), 0)
	return f


## Like `from`, but stops as soon as `count` distinct cells of `targets` are
## settled (nearest first). Settled cells hold exactly the full field's
## distances. Any other cell may hold an upper bound or INF, so read only
## target cells, and treat a target's value as exact only if it is among the
## `count` smallest of the targets.
static func from_until(map: SeaMap, origin: Vector2i, targets: Array[Vector2i], count: int) -> DistanceField:
	var f := DistanceField.new()
	f._width = map.width
	f._height = map.height
	f._padded_width = map.width + 2
	f._dist.resize(f._padded_width * (map.height + 2))
	f._dist.fill(INF)
	var stop: PackedByteArray = PackedByteArray()
	stop.resize(f._dist.size())
	var distinct: int = 0
	for t: Vector2i in targets:
		if map.in_bounds(t):
			var i: int = (t.y + 1) * f._padded_width + t.x + 1
			if stop[i] == 0:
				stop[i] = 1
				distinct += 1
	if map.is_sailable(origin) and count > 0 and distinct > 0:
		f._run(map, origin, stop, mini(count, distinct))
	return f


## Makes `dock`, a cell that is not a dock on the map yet (site placement),
## read as one step beyond its nearest reachable approach cell.
func add_virtual_dock(dock: Vector2i, approaches: Array[Vector2i]) -> void:
	_virtual[dock] = approaches


## INF for land, unreachable or out-of-bounds cells.
func distance_to(cell: Vector2i) -> float:
	if cell.x < 0 or cell.y < 0 or cell.x >= _width or cell.y >= _height:
		return INF
	if not _virtual.is_empty() and _virtual.has(cell):
		var best: float = INF
		for a: Vector2i in _virtual[cell]:
			best = minf(best, distance_to(a) + 1.0)
		return best
	return _dist[(cell.y + 1) * _padded_width + cell.x + 1]


func is_reachable(cell: Vector2i) -> bool:
	return distance_to(cell) != INF


## `stop` flags target cells (padded layout); the run ends once `stop_count`
## of them are settled. stop_count 0 runs to completion.
func _run(map: SeaMap, origin: Vector2i, stop: PackedByteArray, stop_count: int) -> void:
	var remaining: int = stop_count
	var pw: int = _padded_width
	var sea: PackedByteArray = PackedByteArray()
	sea.resize(pw * (_height + 2))
	var dock: PackedByteArray = PackedByteArray()
	dock.resize(pw * (_height + 2))
	var open: PackedByteArray = Passability.open_mask(map)
	for y: int in _height:
		for x: int in _width:
			if open[y * _width + x] == 1:
				sea[(y + 1) * pw + x + 1] = 1
	for d: Vector2i in Passability.all_docks(map):
		if map.is_sailable(d):
			var di: int = (d.y + 1) * pw + d.x + 1
			sea[di] = 0
			dock[di] = 1
	var ortho: PackedInt32Array = PackedInt32Array([1, -1, pw, -pw])
	# Per diagonal: target offset, then its two orthogonal side cells.
	var diag: PackedInt32Array = PackedInt32Array([
		pw + 1, 1, pw, pw - 1, -1, pw, -pw + 1, 1, -pw, -pw - 1, -1, -pw,
	])
	# Binary min-heap of (distance, cell index) as parallel arrays.
	var keys: PackedFloat64Array = PackedFloat64Array()
	var ids: PackedInt32Array = PackedInt32Array()
	var start: int = (origin.y + 1) * pw + origin.x + 1
	_dist[start] = 0.0
	keys.append(0.0)
	ids.append(start)
	while not ids.is_empty():
		var d: float = keys[0]
		var idx: int = ids[0]
		_pop(keys, ids)
		if d > _dist[idx]:
			continue  # stale entry
		if remaining > 0 and stop[idx] == 1:
			remaining -= 1
			if remaining == 0:
				return
		if dock[idx] == 1 and idx != start:
			continue  # a dock ends a path
		for k: int in 4:
			var n: int = idx + ortho[k]
			if (sea[n] == 1 or dock[n] == 1) and d + 1.0 < _dist[n]:
				_dist[n] = d + 1.0
				_push(keys, ids, d + 1.0, n)
		if dock[idx] == 1:
			continue  # a dock origin leaves orthogonally only
		for k: int in 4:
			var n: int = idx + diag[k * 3]
			if sea[n] == 1 and sea[idx + diag[k * 3 + 1]] == 1 and sea[idx + diag[k * 3 + 2]] == 1 \
					and d + DIAGONAL_COST < _dist[n]:
				_dist[n] = d + DIAGONAL_COST
				_push(keys, ids, d + DIAGONAL_COST, n)


static func _before(k1: float, i1: int, k2: float, i2: int) -> bool:
	return k1 < k2 or (k1 == k2 and i1 < i2)


static func _push(keys: PackedFloat64Array, ids: PackedInt32Array, key: float, id: int) -> void:
	var i: int = ids.size()
	keys.append(key)
	ids.append(id)
	while i > 0:
		@warning_ignore("integer_division")
		var p: int = (i - 1) / 2
		if not _before(key, id, keys[p], ids[p]):
			break
		keys[i] = keys[p]
		ids[i] = ids[p]
		i = p
	keys[i] = key
	ids[i] = id


## Removes the root: moves the last entry down from the root (held value, no swaps).
static func _pop(keys: PackedFloat64Array, ids: PackedInt32Array) -> void:
	var size: int = ids.size() - 1
	var key: float = keys[size]
	var id: int = ids[size]
	keys.resize(size)
	ids.resize(size)
	if size == 0:
		return
	var i: int = 0
	while true:
		var c: int = 2 * i + 1
		if c >= size:
			break
		if c + 1 < size and _before(keys[c + 1], ids[c + 1], keys[c], ids[c]):
			c += 1
		if not _before(keys[c], ids[c], key, id):
			break
		keys[i] = keys[c]
		ids[i] = ids[c]
		i = c
	keys[i] = key
	ids[i] = id
