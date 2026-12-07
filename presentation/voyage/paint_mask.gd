class_name PaintMask
extends RefCounted
## Pure helper for paint on hulls (spec M3 T14): which blobs are drawn for a
## ship's `paint_layers` (one shooter captain id per 5 points of coverage, oldest
## first), where they sit on the hull texture, and how the shader's dissolve
## threshold follows `paint_coverage`.

## Side of the per-ship mask image in pixels.
const SIZE: int = 64
## Blob radius in mask pixels.
const BLOB_RADIUS: float = 7.0
## Hull area of the mask (uv) the blobs land in: the sprite is a narrow hull.
const HULL_X: Vector2 = Vector2(0.30, 0.70)
const HULL_Y: Vector2 = Vector2(0.12, 0.88)


## One blob per layer: {"captain_id", "uv": Vector2 in 0..1}. Positions depend on
## the ship id and the layer index only (no RNG state).
static func splats(ship_id: int, layers: Array[int]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in layers.size():
		out.append({"captain_id": layers[i], "uv": splat_uv(ship_id, i)})
	return out


## Deterministic scatter in the hull area.
static func splat_uv(ship_id: int, index: int) -> Vector2:
	var h: int = _hash(ship_id * 7919 + index * 104729 + 17)
	var h2: int = _hash(h + 31337)
	var fx: float = float(h % 1000) / 999.0
	var fy: float = float(h2 % 1000) / 999.0
	return Vector2(lerpf(HULL_X.x, HULL_X.y, fx), lerpf(HULL_Y.x, HULL_Y.y, fy))


## Distinct shooters among the layers, first seen first.
static func distinct_shooters(layers: Array[int]) -> Array[int]:
	var seen: Array[int] = []
	for id: int in layers:
		if not seen.has(id):
			seen.append(id)
	return seen


## The shader keeps a pixel when its noise value is below this threshold:
## 0 with no paint, 1 at full coverage, and linear from 0.3 at the first layer,
## so one fresh hit is visible and a scrubbed ship loses its paint in patches.
static func dissolve_threshold(coverage: int) -> float:
	var t: float = clampf(float(coverage) / 100.0, 0.0, 1.0)
	return 0.0 if t <= 0.0 else 0.3 + 0.7 * t


## Mask image: blobs in the shooters' colours (colour_of: captain id -> Color),
## with a lighter rim.
static func build_image(ship_id: int, layers: Array[int], colour_of: Callable) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for s: Dictionary in splats(ship_id, layers):
		var centre: Vector2 = (s["uv"] as Vector2) * float(SIZE)
		var col: Color = colour_of.call(s["captain_id"])
		var r: int = ceili(BLOB_RADIUS) + 1
		for y: int in range(maxi(0, int(centre.y) - r), mini(SIZE, int(centre.y) + r + 1)):
			for x: int in range(maxi(0, int(centre.x) - r), mini(SIZE, int(centre.x) + r + 1)):
				var d: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(centre)
				if d <= BLOB_RADIUS:
					img.set_pixel(x, y, col.lightened(0.18) if d > BLOB_RADIUS - 1.5 else col)
	return img


static func _hash(v: int) -> int:
	var x: int = (v ^ (v >> 15)) & 0x7fffffff
	x = (x * 40503) & 0x7fffffff
	x = (x ^ (x >> 13)) & 0x7fffffff
	return x
