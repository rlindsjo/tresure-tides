class_name DistanceField
extends RefCounted
## Sea distance from one origin cell to every sea cell (Dijkstra with a binary
## heap). Orthogonal step 1.0, diagonal 1.41421356, no corner cutting (same
## rule as NavGrid). Ties are broken by cell index, so results are deterministic.

const DIAGONAL_COST: float = 1.41421356
const _DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

var _width: int = 0
var _height: int = 0
var _dist: PackedFloat64Array = PackedFloat64Array()


static func from(map: SeaMap, origin: Vector2i) -> DistanceField:
	var f := DistanceField.new()
	f._width = map.width
	f._height = map.height
	f._dist.resize(map.width * map.height)
	f._dist.fill(INF)
	if not map.is_sailable(origin):
		return f
	f._run(map, origin)
	return f


## INF for land, unreachable or out-of-bounds cells.
func distance_to(cell: Vector2i) -> float:
	if cell.x < 0 or cell.y < 0 or cell.x >= _width or cell.y >= _height:
		return INF
	return _dist[cell.y * _width + cell.x]


func is_reachable(cell: Vector2i) -> bool:
	return distance_to(cell) != INF


func _run(map: SeaMap, origin: Vector2i) -> void:
	# Binary min-heap of (distance, cell index), parallel arrays.
	var keys: PackedFloat64Array = PackedFloat64Array()
	var ids: PackedInt32Array = PackedInt32Array()
	_dist[origin.y * _width + origin.x] = 0.0
	_push(keys, ids, 0.0, origin.y * _width + origin.x)
	while not ids.is_empty():
		var d: float = keys[0]
		var idx: int = ids[0]
		_pop(keys, ids)
		if d > _dist[idx]:
			continue  # stale entry
		var cx: int = idx % _width
		var cy: int = idx / _width
		for dir: Vector2i in _DIRS:
			var nx: int = cx + dir.x
			var ny: int = cy + dir.y
			if not map.is_sailable(Vector2i(nx, ny)):
				continue
			var cost: float = 1.0
			if dir.x != 0 and dir.y != 0:
				if not map.is_sailable(Vector2i(cx + dir.x, cy)) \
						or not map.is_sailable(Vector2i(cx, cy + dir.y)):
					continue
				cost = DIAGONAL_COST
			var nidx: int = ny * _width + nx
			var nd: float = d + cost
			if nd < _dist[nidx]:
				_dist[nidx] = nd
				_push(keys, ids, nd, nidx)


static func _less(k1: float, i1: int, k2: float, i2: int) -> bool:
	return k1 < k2 or (k1 == k2 and i1 < i2)


static func _push(keys: PackedFloat64Array, ids: PackedInt32Array, key: float, id: int) -> void:
	keys.append(key)
	ids.append(id)
	var i: int = ids.size() - 1
	while i > 0:
		var p: int = (i - 1) / 2
		if not _less(keys[i], ids[i], keys[p], ids[p]):
			break
		_swap(keys, ids, i, p)
		i = p


static func _pop(keys: PackedFloat64Array, ids: PackedInt32Array) -> void:
	var last: int = ids.size() - 1
	keys[0] = keys[last]
	ids[0] = ids[last]
	keys.resize(last)
	ids.resize(last)
	var i: int = 0
	while true:
		var l: int = 2 * i + 1
		var r: int = l + 1
		var m: int = i
		if l < last and _less(keys[l], ids[l], keys[m], ids[m]):
			m = l
		if r < last and _less(keys[r], ids[r], keys[m], ids[m]):
			m = r
		if m == i:
			break
		_swap(keys, ids, i, m)
		i = m


static func _swap(keys: PackedFloat64Array, ids: PackedInt32Array, a: int, b: int) -> void:
	var tk: float = keys[a]
	keys[a] = keys[b]
	keys[b] = tk
	var ti: int = ids[a]
	ids[a] = ids[b]
	ids[b] = ti
