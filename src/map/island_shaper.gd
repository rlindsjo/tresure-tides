class_name IslandShaper
extends RefCounted
## Grows and paints organic island shapes. Works on plain cell lists and a
## per-cell `allowed` mask (1 = this cell may become land), so it knows
## nothing about other islands.

const SIZE_SMALL_MIN: int = 3
const SIZE_SMALL_MAX: int = 6
const SIZE_MEDIUM_MAX: int = 18
const SIZE_LARGE_MAX: int = 36
const SMALL_CHANCE: float = 0.25
const MEDIUM_CHANCE: float = 0.75  # cumulative
## Share of inner cells painted ROCK (the rest GRASS).
const ROCK_CHANCE: float = 0.22

const _ORTHO: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## A target size: mostly small and medium, a few large.
static func random_size(rng: SeededRandom) -> int:
	var roll: float = rng.randf()
	if roll < SMALL_CHANCE:
		return rng.randi_range(SIZE_SMALL_MIN, SIZE_SMALL_MAX)
	if roll < MEDIUM_CHANCE:
		return rng.randi_range(SIZE_SMALL_MAX + 1, SIZE_MEDIUM_MAX)
	return rng.randi_range(SIZE_MEDIUM_MAX + 1, SIZE_LARGE_MAX)


## Grows a 4-connected blob of up to `target` cells from `start` inside the
## allowed cells, then fills enclosed sea holes. Cells that touch more of the
## blob are likelier, and a random stretch direction makes some islands long.
## Returns the cells in row-major order, or an empty array if `start` is not
## allowed or a hole would swallow a cell that is not allowed.
static func grow(rng: SeededRandom, w: int, h: int, start: Vector2i, target: int, allowed: PackedByteArray) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not _ok(start, w, h, allowed):
		return out
	var inside: Dictionary = {start: true}
	var frontier: Array[Vector2i] = []
	_add_frontier(frontier, inside, start, w, h, allowed)
	var angle: float = rng.randf() * TAU
	var stretch: Vector2 = Vector2(cos(angle), sin(angle))
	var stretch_gain: float = rng.randf_range(0.0, 1.0)
	while inside.size() < target and not frontier.is_empty():
		var weights: Array[float] = []
		var total: float = 0.0
		for c: Vector2i in frontier:
			var touching: int = 0
			for d: Vector2i in _ORTHO:
				if inside.has(c + d):
					touching += 1
			var along: float = absf(Vector2(c - start).dot(stretch)) / 6.0
			var wgt: float = float(touching * touching) * (1.0 + stretch_gain * along)
			weights.append(wgt)
			total += wgt
		var pick: float = rng.randf() * total
		var chosen: int = frontier.size() - 1
		for i: int in frontier.size():
			pick -= weights[i]
			if pick < 0.0:
				chosen = i
				break
		var cell: Vector2i = frontier[chosen]
		frontier.remove_at(chosen)
		inside[cell] = true
		_add_frontier(frontier, inside, cell, w, h, allowed)
	return _fill_holes(inside, w, h, allowed)


## Paints island cells: SAND where any of the 8 neighbours is not part of the
## island, otherwise GRASS with ROCK at `rock_chance` (0.0 paints no rock).
static func paint(map: SeaMap, rng: SeededRandom, cells: Array[Vector2i], rock_chance: float = ROCK_CHANCE) -> void:
	var members: Dictionary = {}
	for c: Vector2i in cells:
		members[c] = true
	for c: Vector2i in cells:
		var edge: bool = false
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				if not members.has(c + Vector2i(dx, dy)):
					edge = true
		var kind: int = TileKind.Kind.SAND
		if not edge:
			kind = TileKind.Kind.ROCK if rng.chance(rock_chance) else TileKind.Kind.GRASS
		map.set_kind(c, kind)


static func _ok(c: Vector2i, w: int, h: int, allowed: PackedByteArray) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < w and c.y < h and allowed[c.y * w + c.x] == 1


static func _add_frontier(frontier: Array[Vector2i], inside: Dictionary, from: Vector2i, w: int, h: int, allowed: PackedByteArray) -> void:
	for d: Vector2i in _ORTHO:
		var n: Vector2i = from + d
		if _ok(n, w, h, allowed) and not inside.has(n) and not frontier.has(n):
			frontier.append(n)


## Adds every cell not reachable from outside the blob's bounding box.
static func _fill_holes(inside: Dictionary, w: int, h: int, allowed: PackedByteArray) -> Array[Vector2i]:
	var lo := Vector2i(w, h)
	var hi := Vector2i(-1, -1)
	for c: Vector2i in inside:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	lo -= Vector2i.ONE
	hi += Vector2i.ONE
	var seen: Dictionary = {lo: true}
	var queue: Array[Vector2i] = [lo]
	var head: int = 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d: Vector2i in _ORTHO:
			var n: Vector2i = c + d
			if n.x < lo.x or n.y < lo.y or n.x > hi.x or n.y > hi.y:
				continue
			if inside.has(n) or seen.has(n):
				continue
			seen[n] = true
			queue.append(n)
	var out: Array[Vector2i] = []
	for y: int in range(lo.y + 1, hi.y):
		for x: int in range(lo.x + 1, hi.x):
			var c := Vector2i(x, y)
			if inside.has(c):
				out.append(c)
			elif not seen.has(c):
				if not _ok(c, w, h, allowed):
					return []
				out.append(c)
	return out
