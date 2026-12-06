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

## Largest outward push of the wobble, in tiles.
const WOBBLE_TILES: float = 0.12
## The whole outline is grown by this much, in tiles, so it always covers the land cells.
const GROW_TILES: float = 0.08
## Edges are cut into pieces of this length (tiles) before the wobble is applied.
const STEP_TILES: float = 0.5
const SMOOTH_ROUNDS: int = 2


## Outer boundary loops of the land (every cell that is not sea), in tile units.
static func loops(map: SeaMap) -> Array[PackedVector2Array]:
	var next: Dictionary = {}
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			if not _is_land(map, c):
				continue
			if not _is_land(map, c + Vector2i(0, -1)):
				_add_edge(next, Vector2i(x, y), Vector2i(x + 1, y))
			if not _is_land(map, c + Vector2i(1, 0)):
				_add_edge(next, Vector2i(x + 1, y), Vector2i(x + 1, y + 1))
			if not _is_land(map, c + Vector2i(0, 1)):
				_add_edge(next, Vector2i(x + 1, y + 1), Vector2i(x, y + 1))
			if not _is_land(map, c + Vector2i(-1, 0)):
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
static func shape(loop: PackedVector2Array) -> PackedVector2Array:
	var pts: PackedVector2Array = _wobbled(loop)
	for i in SMOOTH_ROUNDS:
		pts = _chaikin(pts)
	var px: float = float(ViewConstants.TILE_PX)
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(p * px)
	var grown: Array[PackedVector2Array] = Geometry2D.offset_polygon(out, GROW_TILES * px, Geometry2D.JOIN_ROUND)
	if grown.is_empty():
		return out
	return grown[0]


## Outward push (0..WOBBLE_TILES) at a point in tile units. Same point, same value.
static func wobble_at(p: Vector2) -> float:
	var n: float = 0.5 * sin(p.x * 2.1 + p.y * 1.3) + 0.5 * sin(p.x * 3.7 - p.y * 2.9 + 1.7)
	return WOBBLE_TILES * (0.5 + 0.5 * n)


static func _is_land(map: SeaMap, cell: Vector2i) -> bool:
	return map.in_bounds(cell) and map.get_kind(cell) != TileKind.Kind.SEA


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
