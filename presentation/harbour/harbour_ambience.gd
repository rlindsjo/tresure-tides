class_name HarbourAmbience
extends Node2D
## Gulls and one faint cloud shadow over the harbour view, in its design space.
## The harbour has no simulation tick, so time comes from its own 20 Hz AmbienceClock.
## Gull orbits and the cloud's lane keep clear of the counters panel.

const SEED: int = 7
const ORBIT_SCALE: float = 0.55
const GULL_ANCHORS: Array[Vector2] = [
	Vector2(480.0, 190.0), Vector2(720.0, 260.0), Vector2(300.0, 360.0),
	Vector2(520.0, 450.0), Vector2(780.0, 460.0),
]
const CLOUD_COLOR: Color = Color(0.05, 0.12, 0.2, 0.06)
const CLOUD_RADIUS: Vector2 = Vector2(190.0, 100.0)
const CLOUD_Y: float = 340.0
const CLOUD_SPEED: float = 12.0  ## design px per second
const CLOUD_MARGIN: float = 400.0

var clock := AmbienceClock.new()


func _init() -> void:
	name = "Ambience"
	visible = ViewConstants.AMBIENCE_ENABLED


func _ready() -> void:
	set_process(ViewConstants.AMBIENCE_ENABLED)


func _process(delta: float) -> void:
	clock.advance(delta)
	if is_visible_in_tree():
		queue_redraw()


static func cloud_center(t: float) -> Vector2:
	var span: float = HarbourLayout.SIZE.x + CLOUD_MARGIN * 2.0
	return Vector2(fposmod(CLOUD_MARGIN + CLOUD_SPEED * t, span) - CLOUD_MARGIN, CLOUD_Y)


func _draw() -> void:
	var t: float = clock.time()
	AmbiencePainter.paint_cloud(self, cloud_center(t), CLOUD_RADIUS, CLOUD_COLOR)
	for i in GULL_ANCHORS.size():
		AmbiencePainter.paint_gull(self, GULL_ANCHORS[i], i, t, SEED, ORBIT_SCALE)
