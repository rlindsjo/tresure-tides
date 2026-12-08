class_name DockFit
extends RefCounted
## Fits a dock to an island under the shore buffer. A dock cell is open even
## beside land, but a ship can only use it through an approach cell: an
## orthogonal neighbour that is open by the buffer rule (Passability). A dock
## with none is moved outward over a pier: a straight line of at most
## MapRules.DOCK_MAX_SHIFT water cells that starts beside an island tile and
## runs away from it, the dock being the far end. Pier cells are closed to
## ships (Passability).

const _ORTHO: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


## A dock and the pier cells leading to it (empty if the dock touches land).
class Fit extends RefCounted:
	var dock: Vector2i = Vector2i.ZERO
	var pier: Array[Vector2i] = []


## The dock for `first` (a water cell beside the island `tiles`): `first`
## itself when it has an approach cell, otherwise the nearest cell that does
## (Chebyshev distance from `first` at most DOCK_MAX_SHIFT, ties by lowest y,
## then lowest x, then the shorter pier). `forbidden` holds cells the dock and
## pier may not use; `reach`, if given, must reach an approach cell. Null if
## nothing fits.
static func fit(map: SeaMap, tiles: Array[Vector2i], first: Vector2i,
		forbidden: Dictionary = {}, reach: DistanceField = null) -> Fit:
	var best: Fit = null
	var pool: Array[Fit] = _direct(map, tiles, forbidden, reach, true)
	pool.append_array(_piered(map, tiles, forbidden, reach))
	for f: Fit in pool:
		if _chebyshev(f.dock, first) > MapRules.DOCK_MAX_SHIFT:
			continue
		if best == null or _closer(f, best, first):
			best = f
	return best


## Where a harbour dock may go for an island: every water cell touching the
## island with an approach cell (orthogonal contacts if any exist, else
## diagonal ones), or, if there is none, the shortest piers that give one. In
## a stable order (pier length, then y, then x).
static func options(map: SeaMap, tiles: Array[Vector2i], forbidden: Dictionary = {},
		reach: DistanceField = null) -> Array[Fit]:
	var direct: Array[Fit] = _direct(map, tiles, forbidden, reach, false)
	if not direct.is_empty():
		return direct
	var piers: Array[Fit] = _piered(map, tiles, forbidden, reach)
	piers.sort_custom(func(a: Fit, b: Fit) -> bool:
		if a.pier.size() != b.pier.size():
			return a.pier.size() < b.pier.size()
		return _cell_before(a.dock, b.dock))
	if piers.is_empty():
		return piers
	var shortest: int = piers[0].pier.size()
	var best: Array[Fit] = []
	for f: Fit in piers:
		if f.pier.size() == shortest:
			best.append(f)
	return best


## True if `dock` (with `pier`) has an open orthogonal neighbour, reachable
## through `reach` if given.
static func has_approach(map: SeaMap, dock: Vector2i, pier: Array[Vector2i], reach: DistanceField = null) -> bool:
	for n: Vector2i in Passability.approach_cells(map, dock, pier):
		if reach == null or reach.is_reachable(n):
			return true
	return false


## Water cells touching the island (8 neighbours) that have an approach cell.
## `any_contact` keeps diagonal contacts even when orthogonal ones exist.
static func _direct(map: SeaMap, tiles: Array[Vector2i], forbidden: Dictionary,
		reach: DistanceField, any_contact: bool) -> Array[Fit]:
	var members: Dictionary = {}
	for t: Vector2i in tiles:
		members[t] = true
	var ortho: Dictionary = {}
	var diag: Dictionary = {}
	for t: Vector2i in tiles:
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var n := Vector2i(t.x + dx, t.y + dy)
				if (dx == 0 and dy == 0) or members.has(n) or not map.is_sailable(n) or forbidden.has(n):
					continue
				if dx == 0 or dy == 0:
					ortho[n] = true
				else:
					diag[n] = true
	var out: Array[Fit] = []
	var cells: Array = ortho.keys()
	if any_contact or ortho.is_empty():
		for c: Variant in diag.keys():
			if not ortho.has(c):
				cells.append(c)
	var typed: Array[Vector2i] = []
	for c: Variant in cells:
		typed.append(c)
	typed.sort_custom(_cell_before)
	for c: Vector2i in typed:
		if has_approach(map, c, [] as Array[Vector2i], reach):
			var f := Fit.new()
			f.dock = c
			out.append(f)
	return out


## Docks at the end of a straight pier of 1 to DOCK_MAX_SHIFT cells (the dock
## is the cell after the last pier cell). The line starts beside an island
## tile and runs away from it.
static func _piered(map: SeaMap, tiles: Array[Vector2i], forbidden: Dictionary,
		reach: DistanceField) -> Array[Fit]:
	var members: Dictionary = {}
	for t: Vector2i in tiles:
		members[t] = true
	var out: Array[Fit] = []
	var seen: Dictionary = {}
	for t: Vector2i in tiles:
		for d: Vector2i in _ORTHO:
			var pier: Array[Vector2i] = []
			var cell: Vector2i = t + d
			for _k: int in MapRules.DOCK_MAX_SHIFT:
				if members.has(cell) or not map.is_sailable(cell) or forbidden.has(cell):
					break
				var next: Vector2i = cell + d
				pier.append(cell)
				if members.has(next) or not map.is_sailable(next) or forbidden.has(next):
					break
				if has_approach(map, next, pier, reach):
					var f := Fit.new()
					f.dock = next
					f.pier = pier.duplicate()
					var id: String = "%s:%s" % [next, f.pier]
					if not seen.has(id):
						seen[id] = true
						out.append(f)
				cell = next
	return out


static func _closer(a: Fit, b: Fit, first: Vector2i) -> bool:
	var da: int = _chebyshev(a.dock, first)
	var db: int = _chebyshev(b.dock, first)
	if da != db:
		return da < db
	if a.dock != b.dock:
		return _cell_before(a.dock, b.dock)
	return a.pier.size() < b.pier.size()


static func _chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


static func _cell_before(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)
