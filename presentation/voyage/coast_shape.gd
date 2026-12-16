class_name CoastShape
extends RefCounted
## Pure coastline geometry. The Kenney coast tiles do not line up with each other, so
## the island's edge is drawn as one smooth outline instead (see CoastLayer).
##
## loops(map): the outer boundary of every land mass as a closed loop of grid corners
## (tile units), clockwise on screen. Out of bounds counts as sea. Lakes (loops that
## run the other way round) are left out.
## shape(loop): that loop as a smooth outline in world pixels. The wobble depends only
## on the position, never on the loop, so neighbouring coast agrees; it only pushes
## outwards, and the result is grown by GROW_TILES, so the shape always covers the land cells.

## Inner corners and notches are filled with this radius, in tiles.
const FILL_TILES: float = 1.0
## Outer corners are rounded with this radius, in tiles. Must stay under 3.4 * GROW_TILES
## (or land corners stick out) and under 0.5 + GROW_TILES (or one-tile arms vanish).
const ROUND_TILES: float = 0.7
## Grass edge: inner corners filled and outer corners rounded with these radii, in tiles.
const GRASS_FILL_TILES: float = 0.8
const GRASS_ROUND_TILES: float = 0.4
## Leafy grass edge: target length of one lobe and the largest lobe height, in pixels.
const LEAF_PX: float = 15.0
const LEAF_HEIGHT_PX: float = 7.0
## Largest outward push of the wobble, in tiles.
const WOBBLE_TILES: float = 0.12
## The whole outline is grown by this much, in tiles, so it always covers the land cells.
const GROW_TILES: float = 0.25
## Edges are cut into pieces of this length (tiles) before the wobble is applied.
const STEP_TILES: float = 0.5
const SMOOTH_ROUNDS: int = 2


## Outer boundary loops of the land (every cell that is not sea), in tile units.
static func loops(map: SeaMap) -> Array[PackedVector2Array]:
	return _loops_of(map, _is_land)


## Outer boundary loops of the grass (grass and rock cells), in tile units.
static func grass_loops(map: SeaMap) -> Array[PackedVector2Array]:
	return _loops_of(map, _is_grass)


static func _loops_of(map: SeaMap, inside: Callable) -> Array[PackedVector2Array]:
	var next: Dictionary = {}
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			if not inside.call(map, c):
				continue
			if not inside.call(map, c + Vector2i(0, -1)):
				_add_edge(next, Vector2i(x, y), Vector2i(x + 1, y))
			if not inside.call(map, c + Vector2i(1, 0)):
				_add_edge(next, Vector2i(x + 1, y), Vector2i(x + 1, y + 1))
			if not inside.call(map, c + Vector2i(0, 1)):
				_add_edge(next, Vector2i(x + 1, y + 1), Vector2i(x, y + 1))
			if not inside.call(map, c + Vector2i(-1, 0)):
				_add_edge(next, Vector2i(x, y + 1), Vector2i(x, y))
	var out: Array[PackedVector2Array] = []
	var starts: Array = next.keys()
	starts.sort()
	for start: Vector2i in starts:
		while not (next[start] as Array).is_empty():
			var loop: PackedVector2Array = _follow(next, start)
			if _signed_area(loop) > 0.0:
				out.append(loop)
	return out


## Smooth world-pixel outline of one loop from loops().
static func shape(loop: PackedVector2Array, fill: float = FILL_TILES) -> PackedVector2Array:
	var pts: PackedVector2Array = _offset(loop, fill, Geometry2D.JOIN_ROUND)
	pts = _offset(pts, -fill, Geometry2D.JOIN_ROUND)
	pts = _offset(pts, GROW_TILES, Geometry2D.JOIN_MITER)
	pts = _offset(pts, -ROUND_TILES, Geometry2D.JOIN_ROUND)
	pts = _offset(pts, ROUND_TILES, Geometry2D.JOIN_ROUND)
	return _finish(pts)


## True if the world-pixel point is inside the outline. Use this instead of
## Geometry2D.is_point_in_polygon alone, which can report points far outside as inside.
static func contains(outline: PackedVector2Array, point: Vector2) -> bool:
	return bounds(outline).has_point(point) and Geometry2D.is_point_in_polygon(point, outline)


static func bounds(outline: PackedVector2Array) -> Rect2:
	var box := Rect2(outline[0], Vector2.ZERO)
	for p: Vector2 in outline:
		box = box.expand(p)
	return box


## Smooth world-pixel outline of one loop from grass_loops(). Not grown: it sits in the sand.
static func grass_shape(loop: PackedVector2Array) -> PackedVector2Array:
	var pts: PackedVector2Array = _offset(loop, GRASS_FILL_TILES, Geometry2D.JOIN_ROUND)
	pts = _offset(pts, -GRASS_FILL_TILES - GRASS_ROUND_TILES, Geometry2D.JOIN_ROUND)
	pts = _offset(pts, GRASS_ROUND_TILES, Geometry2D.JOIN_ROUND)
	return _finish(pts)


## A grass_shape() outline with round leaf lobes pushed outwards along it. Lobe height
## varies with position, so leafy clumps alternate with calmer stretches.
static func foliage(outline: PackedVector2Array) -> PackedVector2Array:
	var n: int = outline.size()
	var length: float = 0.0
	for i in n:
		length += outline[i].distance_to(outline[(i + 1) % n])
	if n < 3 or length <= 0.0:
		return outline
	var lobes: int = maxi(3, int(round(length / LEAF_PX)))
	var lobe_len: float = length / float(lobes)
	var samples: int = lobes * 8
	var out := PackedVector2Array()
	var seg: int = 0
	var seg_start: float = 0.0
	for k in samples:
		var s: float = length * float(k) / float(samples)
		while seg < n - 1 and seg_start + outline[seg].distance_to(outline[(seg + 1) % n]) < s:
			seg_start += outline[seg].distance_to(outline[(seg + 1) % n])
			seg += 1
		var a: Vector2 = outline[seg]
		var b: Vector2 = outline[(seg + 1) % n]
		var p: Vector2 = a.lerp(b, clampf((s - seg_start) / maxf(a.distance_to(b), 0.001), 0.0, 1.0))
		var clump: float = 0.6 + 0.4 * sin(p.x * 0.043 + p.y * 0.061) + 0.25 * sin(p.x * 0.097 - p.y * 0.083 + 2.0)
		var height: float = LEAF_HEIGHT_PX * clampf(clump, 0.15, 1.0)
		var arc: float = sqrt(absf(sin(PI * s / lobe_len)))
		out.append(p + _outward(b - a) * height * arc)
	return out


static func _finish(tiles: PackedVector2Array) -> PackedVector2Array:
	var pts: PackedVector2Array = _wobbled(tiles)
	for i in SMOOTH_ROUNDS:
		pts = _chaikin(pts)
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(p * float(ViewConstants.TILE_PX))
	return out


## Largest outer polygon of the offset (holes and slivers dropped), clockwise on screen.
static func _offset(pts: PackedVector2Array, delta: float, join: Geometry2D.PolyJoinType) -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_area: float = 0.0
	for poly: PackedVector2Array in Geometry2D.offset_polygon(pts, delta, join):
		var area: float = absf(_signed_area(poly))
		if area > best_area:
			best_area = area
			best = poly
	if best.is_empty():
		return pts
	if _signed_area(best) < 0.0:
		best.reverse()
	return best


static var _cached_map_id: int = 0
static var _cached_shapes: Array[PackedVector2Array] = []
static var _cached_bounds: Array[Rect2] = []


## The drawn coast outlines of `map` in world pixels. Kept for the last map asked for;
## a map's land does not change during a voyage.
static func shapes_for(map: SeaMap) -> Array[PackedVector2Array]:
	if map.get_instance_id() != _cached_map_id:
		_cached_map_id = map.get_instance_id()
		_cached_shapes = []
		_cached_bounds = []
		for loop: PackedVector2Array in loops(map):
			_cached_shapes.append(shape(loop))
			_cached_bounds.append(bounds(_cached_shapes[-1]))
	return _cached_shapes


## `route` (tile units) cut where a boat rowing along it first touches the drawn coast
## with its bow, `bow` tiles ahead of its centre. Unchanged if it never does.
static func clip_route(map: SeaMap, route: Array[Vector2], bow: float) -> Array[Vector2]:
	var shapes: Array[PackedVector2Array] = shapes_for(map)
	var out: Array[Vector2] = [route[0]]
	for i: int in range(route.size() - 1):
		var a: Vector2 = route[i]
		var b: Vector2 = route[i + 1]
		var length: float = a.distance_to(b)
		if length < 0.0001:
			continue
		var dir: Vector2 = (b - a) / length
		var steps: int = int(ceil(length / 0.02))
		var clear: Vector2 = a
		for k in range(steps + 1):
			var p: Vector2 = a.lerp(b, float(k) / float(steps))
			if _on_land(shapes, p + dir * bow):
				out.append(clear)
				return out
			clear = p
		out.append(b)
	return out


static func _on_land(shapes: Array[PackedVector2Array], p: Vector2) -> bool:
	var q: Vector2 = p * float(ViewConstants.TILE_PX)
	for i: int in shapes.size():
		if _cached_bounds[i].has_point(q) and Geometry2D.is_point_in_polygon(q, shapes[i]):
			return true
	return false


## Outward push (0..WOBBLE_TILES) at a point in tile units. Same point, same value.
static func wobble_at(p: Vector2) -> float:
	var n: float = 0.5 * sin(p.x * 2.1 + p.y * 1.3) + 0.5 * sin(p.x * 3.7 - p.y * 2.9 + 1.7)
	return WOBBLE_TILES * (0.5 + 0.5 * n)


static func _is_land(map: SeaMap, cell: Vector2i) -> bool:
	return map.in_bounds(cell) and map.get_kind(cell) != TileKind.Kind.SEA


static func _is_grass(map: SeaMap, cell: Vector2i) -> bool:
	if not map.in_bounds(cell):
		return false
	var kind: int = map.get_kind(cell)
	return kind == TileKind.Kind.GRASS or kind == TileKind.Kind.ROCK


static func _add_edge(next: Dictionary, from: Vector2i, to: Vector2i) -> void:
	if not next.has(from):
		next[from] = []
	(next[from] as Array).append(to)


## Walks edges from `start` until the loop closes, removing them from `next`.
static func _follow(next: Dictionary, start: Vector2i) -> PackedVector2Array:
	var loop := PackedVector2Array()
	var at: Vector2i = start
	while true:
		loop.append(Vector2(at))
		var outs: Array = next[at]
		var to: Vector2i = outs.pop_front()
		at = to
		if at == start:
			break
	return loop


## Positive for a clockwise loop on screen (y down); lakes are negative.
static func _signed_area(loop: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i in loop.size():
		var a: Vector2 = loop[i]
		var b: Vector2 = loop[(i + 1) % loop.size()]
		sum += a.x * b.y - b.x * a.y
	return sum * 0.5


## Cuts the edges into short pieces and pushes each point outwards by wobble_at.
static func _wobbled(loop: PackedVector2Array) -> PackedVector2Array:
	var dense := PackedVector2Array()
	for i in loop.size():
		var a: Vector2 = loop[i]
		var b: Vector2 = loop[(i + 1) % loop.size()]
		var pieces: int = maxi(1, int(round(a.distance_to(b) / STEP_TILES)))
		for k in pieces:
			dense.append(a.lerp(b, float(k) / float(pieces)))
	var out := PackedVector2Array()
	var n: int = dense.size()
	for i in n:
		var prev: Vector2 = dense[(i - 1 + n) % n]
		var cur: Vector2 = dense[i]
		var nxt: Vector2 = dense[(i + 1) % n]
		var normal: Vector2 = _outward(cur - prev) + _outward(nxt - cur)
		normal = normal.normalized()
		out.append(cur + normal * wobble_at(cur))
	return out


## Outward unit normal of a clockwise-loop edge direction (land lies on its right).
static func _outward(d: Vector2) -> Vector2:
	return Vector2(d.y, -d.x).normalized()


static func _chaikin(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n: int = pts.size()
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		out.append(a.lerp(b, 0.25))
		out.append(a.lerp(b, 0.75))
	return out
