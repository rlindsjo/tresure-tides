class_name AmbienceGeometry
extends RefCounted
## Pure, build-time geometry for the voyage ambience: foam dashes off the coast,
## glint spots on the open sea and gull anchors over the islands. Same map, same output.

## Distance of each foam band from the drawn coast outline, in px.
const FOAM_OFFSETS_PX: Array[float] = [8.0, 17.0]
const FOAM_GROUPS: int = 3
const FOAM_SAMPLE_PX: float = 9.0


## Foam dashes as draw_multiline() point pairs, one array per band and group
## (index band * FOAM_GROUPS + group).
static func foam(map: SeaMap) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for i in FOAM_OFFSETS_PX.size() * FOAM_GROUPS:
		out.append(PackedVector2Array())
	for loop: PackedVector2Array in CoastShape.loops(map):
		var shape: PackedVector2Array = CoastShape.shape(loop)
		for band in FOAM_OFFSETS_PX.size():
			for outline: PackedVector2Array in Geometry2D.offset_polygon(shape, FOAM_OFFSETS_PX[band], Geometry2D.JOIN_ROUND):
				_add_dashes(out, band, outline, map.seed + band)
	return out


static func _add_dashes(out: Array[PackedVector2Array], band: int, outline: PackedVector2Array, seed_value: int) -> void:
	var pts: PackedVector2Array = resample(outline, FOAM_SAMPLE_PX)
	var n: int = pts.size()
	var i: int = 0
	var dash: int = 0
	while i < n:
		var on: int = 2 + int(AmbienceMotion.hash01(dash, seed_value, 20) * 3.0)
		var gap: int = 1 + int(AmbienceMotion.hash01(dash, seed_value, 21) * 2.0)
		var group: int = int(AmbienceMotion.hash01(dash, seed_value, 22) * float(FOAM_GROUPS))
		var slot: int = band * FOAM_GROUPS + group
		for k in range(i, mini(i + on, n)):
			out[slot].append(pts[k])
			out[slot].append(pts[(k + 1) % n])
		i += on + gap
		dash += 1


## Points every `step` px (roughly) along a closed polygon.
static func resample(loop: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in loop.size():
		var a: Vector2 = loop[i]
		var b: Vector2 = loop[(i + 1) % loop.size()]
		var pieces: int = ceili(a.distance_to(b) / step)
		for k in pieces:
			var p: Vector2 = a.lerp(b, float(k) / float(pieces))
			# Round joins give many tiny edges; merge them.
			if out.is_empty() or out[out.size() - 1].distance_to(p) >= step * 0.6:
				out.append(p)
	return out


## Up to `count` world-px points on open sea: in a sea cell with no land among its
## eight neighbours, at most one per cell, spread over the map by hash.
static func sea_points(map: SeaMap, count: int, seed_value: int) -> PackedVector2Array:
	var cells: Array[Vector2i] = []
	for y in map.height:
		for x in map.width:
			if _is_open_sea(map, Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	var out := PackedVector2Array()
	var n: int = cells.size()
	var take: int = mini(count, n)
	if take <= 0:
		return out
	var step: float = float(n) / float(take)
	for i in take:
		var pick: int = mini(int((float(i) + AmbienceMotion.hash01(i, seed_value, 30)) * step), n - 1)
		var jitter := Vector2(AmbienceMotion.hash01(i, seed_value, 31), AmbienceMotion.hash01(i, seed_value, 32))
		out.append((Vector2(cells[pick]) + Vector2(0.15, 0.15) + jitter * 0.7) * float(ViewConstants.TILE_PX))
	return out


static func _is_open_sea(map: SeaMap, cell: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var c: Vector2i = cell + Vector2i(dx, dy)
			if map.in_bounds(c) and map.get_kind(c) != TileKind.Kind.SEA:
				return false
	return true


## Up to `count` world-px gull anchors, each the centre of a land cell, dealt
## round-robin over the islands from the largest down.
static func gull_anchors(map: SeaMap, count: int, seed_value: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if count <= 0:
		return out
	var islands: Array[Array] = _land_by_loop(map)
	if islands.is_empty():
		return out
	for i in count:
		var cells: Array = islands[i % islands.size()]
		var cell: Vector2i = cells[int(AmbienceMotion.hash01(i, seed_value, 33) * float(cells.size()))]
		out.append((Vector2(cell) + Vector2(0.5, 0.5)) * float(ViewConstants.TILE_PX))
	return out


## The land cells of each outer coast loop, largest island first.
static func _land_by_loop(map: SeaMap) -> Array[Array]:
	var loops: Array[PackedVector2Array] = CoastShape.loops(map)
	var islands: Array[Array] = []
	for loop: PackedVector2Array in loops:
		islands.append([])
	for y in map.height:
		for x in map.width:
			var cell := Vector2i(x, y)
			if map.get_kind(cell) == TileKind.Kind.SEA:
				continue
			for i in loops.size():
				if Geometry2D.is_point_in_polygon(Vector2(cell) + Vector2(0.5, 0.5), loops[i]):
					islands[i].append(cell)
					break
	var out: Array[Array] = []
	for cells: Array in islands:
		if not cells.is_empty():
			out.append(cells)
	# Ties break on the first cell, so the order does not depend on the sort.
	out.sort_custom(func(a: Array, b: Array) -> bool:
		if a.size() != b.size():
			return a.size() > b.size()
		return a[0] < b[0])
	return out
