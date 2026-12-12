class_name HarbourLayout
extends RefCounted
## Pure layout for the harbour view: where the 9 plots sit on the island (in a
## 960 x 600 design space) and what each building shows. No nodes, no state
## changes; the view only reads HarbourState.

const SIZE: Vector2 = Vector2(960.0, 600.0)
## Island oval (centre and half-size) the plots sit on.
const ISLAND_CENTER: Vector2 = Vector2(480.0, 330.0)
const ISLAND_RADIUS: Vector2 = Vector2(400.0, 215.0)
const PLOT_SIZE: float = 100.0
## Width of the text under a building; wider than the plot so that
## "Lumber camp Lv 1 > 2" is not clipped.
const LABEL_WIDTH: float = 180.0

## Centre of each plot 0..8: dock on the south shore, building plots around the
## island, the two decoration plots (7, 8) inland by the middle.
const PLOT_CENTERS: Array[Vector2] = [
	Vector2(480.0, 470.0),  # 0 dock (south shore)
	Vector2(260.0, 420.0),  # 1
	Vector2(700.0, 420.0),  # 2
	Vector2(190.0, 300.0),  # 3
	Vector2(770.0, 300.0),  # 4
	Vector2(330.0, 215.0),  # 5
	Vector2(630.0, 215.0),  # 6
	Vector2(430.0, 320.0),  # 7 decoration
	Vector2(530.0, 320.0),  # 8 decoration
]

## Display names for building labels.
const NAMES: Dictionary = {
	BuildingData.DOCK: "Dock", BuildingData.SHIPYARD: "Shipyard",
	BuildingData.LUMBER_CAMP: "Lumber camp", BuildingData.FISHERY: "Fishery",
	BuildingData.LIGHTHOUSE: "Lighthouse", BuildingData.MAP_MAKER: "Map maker",
	BuildingData.TAVERN: "Tavern",
}


## Places the design space in a viewport: uniform scale, as large as fits, centred.
static func fit(viewport_size: Vector2) -> Transform2D:
	var factor: float = minf(viewport_size.x / SIZE.x, viewport_size.y / SIZE.y)
	return Transform2D(0.0, Vector2(factor, factor), 0.0, (viewport_size - SIZE * factor) * 0.5)


static func plot_center(plot: int) -> Vector2:
	return PLOT_CENTERS[plot]


static func plot_rect(plot: int) -> Rect2:
	var c: Vector2 = PLOT_CENTERS[plot]
	return Rect2(c - Vector2(PLOT_SIZE, PLOT_SIZE) * 0.5, Vector2(PLOT_SIZE, PLOT_SIZE))


## Where a plot's building label starts (left end of the baseline): centred
## under the plot.
static func label_position(plot: int) -> Vector2:
	return PLOT_CENTERS[plot] + Vector2(-LABEL_WIDTH * 0.5, PLOT_SIZE * 0.5 + 14.0)


## Height of the build panel's scrolling middle: its content, but no more than
## what fits between the panel `top` and the bottom screen margin once the rest
## of the panel (`chrome`) is taken off.
static func scroll_height(content: float, viewport_height: float, top: float, chrome: float) -> float:
	var room: float = viewport_height - PanelStyle.SCREEN_MARGIN - top - chrome
	return minf(content, maxf(room, HarbourButton.MIN_HEIGHT))


## The plot under `point` (design space), or -1.
static func plot_at(point: Vector2) -> int:
	for i: int in PLOT_CENTERS.size():
		if plot_rect(i).has_point(point):
			return i
	return -1


## Label under a building: "Name Lv N", or "Name Lv N > M" while work runs.
static func label_for(b: HarbourBuilding) -> String:
	if b.is_busy():
		return "%s Lv %d > %d" % [NAMES[b.id], b.level, b.upgrade_to]
	return "%s Lv %d" % [NAMES[b.id], b.level]


## How many floors a building draws (1 to 3); 0 while under first
## construction (the view draws a scaffold).
static func storeys(b: HarbourBuilding) -> int:
	return clampi(b.level, 0, 3)


## "Gold 20", "Wood 10", "Fish 0" counter lines.
static func counter_lines(s: HarbourState) -> Array[String]:
	return ["Gold %d" % s.gold, "Wood %d" % s.wood, "Fish %d" % s.fish]
