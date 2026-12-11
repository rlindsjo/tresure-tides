class_name AmbienceMotion
extends RefCounted
## Pure motion helpers for the voyage ambience (cloud shadows, gulls, shimmer).
## Everything is a function of time (seconds) and integer hashes, so a frame is
## reproducible and nothing here touches the simulation or its random generator.

const MAX_CLOUDS: int = 6
const MAX_GULLS: int = 8
const MAX_SHIMMERS: int = 120

const CLOUD_DRIFT: Vector2 = Vector2(14.0, 5.0)  ## world px per second
const GULL_RADIUS_MIN: float = 70.0
const GULL_RADIUS_MAX: float = 180.0


## Stable pseudo-random value in [0, 1) from three ints.
static func hash01(a: int, b: int, salt: int) -> float:
	var h: int = (a * 73856093) ^ (b * 19349663) ^ (salt * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / float(0x1000000)


## Cloud shadow centre at time t, wrapped over the world rectangle plus a margin.
static func cloud_center(index: int, t: float, world: Vector2, seed_value: int, margin: float = 300.0) -> Vector2:
	var span: Vector2 = world + Vector2(margin, margin) * 2.0
	var speed: float = 0.6 + hash01(index, seed_value, 3)
	var start := Vector2(hash01(index, seed_value, 1), hash01(index, seed_value, 2)) * span
	var p: Vector2 = start + CLOUD_DRIFT * speed * t
	return Vector2(fposmod(p.x, span.x), fposmod(p.y, span.y)) - Vector2(margin, margin)


## Cloud shadow half-size in px (wide blobs).
static func cloud_radius(index: int, seed_value: int) -> Vector2:
	var r: float = 160.0 + 140.0 * hash01(index, seed_value, 4)
	return Vector2(r, r * (0.55 + 0.25 * hash01(index, seed_value, 5)))


## Gull position circling an anchor. Direction and speed differ per gull.
static func gull_position(anchor: Vector2, index: int, t: float, seed_value: int) -> Vector2:
	var radius: float = lerpf(GULL_RADIUS_MIN, GULL_RADIUS_MAX, hash01(index, seed_value, 6))
	var dir: float = 1.0 if hash01(index, seed_value, 7) < 0.5 else -1.0
	var rate: float = dir * (0.25 + 0.2 * hash01(index, seed_value, 8))
	var angle: float = hash01(index, seed_value, 9) * TAU + rate * t
	return anchor + Vector2(cos(angle), sin(angle) * 0.7) * radius


## Heading (radians) of a gull at time t: the tangent of its orbit.
static func gull_heading(anchor: Vector2, index: int, t: float, seed_value: int) -> float:
	var ahead: Vector2 = gull_position(anchor, index, t + 0.05, seed_value)
	return (ahead - gull_position(anchor, index, t, seed_value)).angle()


## Wing flap in [-1, 1].
static func gull_flap(index: int, t: float, seed_value: int) -> float:
	return sin(t * 5.0 + hash01(index, seed_value, 10) * TAU)


## Shimmer brightness in [0, 1]: a slow pulse with a per-spot phase.
static func shimmer_alpha(index: int, t: float, seed_value: int) -> float:
	var s: float = sin(t * 1.3 + hash01(index, seed_value, 11) * TAU)
	return clampf(s, 0.0, 1.0)


## Up to `count` points spread evenly along the loops (world px), picked by hash
## so the same shape always gives the same spots. Returns [] when there are none.
static func pick_points(loops: Array[PackedVector2Array], count: int, seed_value: int) -> PackedVector2Array:
	var all := PackedVector2Array()
	for loop: PackedVector2Array in loops:
		all.append_array(loop)
	var out := PackedVector2Array()
	var n: int = all.size()
	if n == 0 or count <= 0:
		return out
	var take: int = mini(count, n)
	var step: float = float(n) / float(take)
	for i in take:
		var jitter: float = hash01(i, n, seed_value) * step
		out.append(all[mini(int(float(i) * step + jitter), n - 1)])
	return out
