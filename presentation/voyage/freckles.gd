class_name Freckles
extends RefCounted
## Pure placement of the small light and dark marks on sand and grass, in loose
## clusters like the ones in the Kenney tiles. Same map, same freckles.
## Each freckle: {pos: Vector2 in pixels, size: float, grass: bool, light: bool}.

const CLUSTER_PERCENT: int = 40
const MIN_MARKS: int = 4
const MAX_MARKS: int = 8
const SPREAD_PX: float = 24.0


static func plan(map: SeaMap) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for y in map.height:
		for x in map.width:
			var kind: int = map.get_kind(Vector2i(x, y))
			if kind == TileKind.Kind.SEA:
				continue
			var rng: int = absi(x * 73856093 ^ y * 19349663) + 1
			rng = _next(rng)
			if rng % 100 >= CLUSTER_PERCENT:
				continue
			rng = _next(rng)
			var light: bool = rng % 2 == 0
			rng = _next(rng)
			var marks: int = MIN_MARKS + rng % (MAX_MARKS - MIN_MARKS + 1)
			var centre: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) * float(ViewConstants.TILE_PX)
			for i in marks:
				rng = _next(rng)
				var angle: float = TAU * float(rng % 3600) / 3600.0
				rng = _next(rng)
				var dist: float = SPREAD_PX * float(rng % 1000) / 1000.0
				rng = _next(rng)
				out.append({"pos": centre + Vector2.from_angle(angle) * dist,
					"size": 1.5 + float(rng % 3),
					"grass": kind != TileKind.Kind.SAND, "light": light})
	return out


## Park-Miller step: a local hash sequence, so no shared random state is touched.
static func _next(value: int) -> int:
	return (value % 2147483646 + 1) * 48271 % 2147483647
