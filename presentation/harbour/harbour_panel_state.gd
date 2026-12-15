class_name HarbourPanelState
extends RefCounted
## Pure helper for the harbour build panel: turns (state, plot, now) into plain
## data the panel only has to show. Never changes the state; the panel calls
## HarbourRules itself when a button is pressed.
##
## for_plot() returns a Dictionary with "kind":
##   "decor"    plots 7/8 (statues): "title", "rows" (CosmeticLook.statue_rows)
##   "cosmetics" flags and sails (for_cosmetics): "title", "flags", "sails"
##   "empty"    a free building plot: "options" = one entry per building not built yet
##   "building" a built plot: title, level, status (idle/busy/max), effect,
##              progress (0..1), remaining, remaining_text, next, collect
## An option / "next" entry has: id, name, level, cost (Array[int]), cost_text,
## time_text, effect, affordable.

const KIND_DECOR: String = "decor"
const KIND_COSMETICS: String = "cosmetics"
const KIND_EMPTY: String = "empty"
const KIND_BUILDING: String = "building"
const STATUS_IDLE: String = "idle"
const STATUS_BUSY: String = "busy"
const STATUS_MAX: String = "max"

## What each non-producer building does at each level (index = level - 1).
## Producer text is made from BuildingData, see effect_text().
const EFFECTS: Dictionary = {
	BuildingData.DOCK: ["Trade fee 100%, full clean 60", "Trade fee 125%, full clean 40", "Trade fee 150%, full clean 20"],
	BuildingData.SHIPYARD: ["Buy sloops", "Also buy brigantines", "Also buy galleons"],
	BuildingData.LIGHTHOUSE: ["See 1 tile further", "See 2 tiles further"],
	BuildingData.MAP_MAKER: ["A third chart to pick from", "Third chart and a starting map piece"],
	BuildingData.TAVERN: ["Fed crew: reload -10%, salvage and claim -15%",
		"Fed crew: reload -20%, salvage and claim -30%", "Fed crew: reload -30%, salvage and claim -45%"],
}


static func for_plot(state: HarbourState, plot: int, now: int) -> Dictionary:
	if not BuildingData.is_plot(plot):
		return {}
	if BuildingData.is_decor_plot(plot):
		return {"kind": KIND_DECOR, "plot": plot, "title": "Decoration spot",
			"rows": CosmeticLook.statue_rows(state, plot)}
	var b: HarbourBuilding = state.building_on_plot(plot)
	if b == null:
		return _empty_info(state, plot)
	return _building_info(state, b, now)


## The flags and sails panel (not tied to a plot).
static func for_cosmetics(state: HarbourState) -> Dictionary:
	return {"kind": KIND_COSMETICS, "title": "Flags and sails",
		"flags": CosmeticLook.rows(state, CosmeticData.FLAG),
		"sails": CosmeticLook.rows(state, CosmeticData.SAIL)}


static func _empty_info(state: HarbourState, plot: int) -> Dictionary:
	var options: Array[Dictionary] = []
	for id: String in BuildingData.IDS:
		if not state.buildings.has(id):
			options.append(_entry(state, id, 1))
	return {"kind": KIND_EMPTY, "plot": plot, "title": "Free plot", "options": options}


static func _building_info(state: HarbourState, b: HarbourBuilding, now: int) -> Dictionary:
	var t: int = state.effective_time(now)
	var top: int = BuildingData.max_level(b.id)
	var info: Dictionary = {"kind": KIND_BUILDING, "plot": b.plot, "id": b.id,
		"title": HarbourLayout.label_for(b), "level": b.level, "max_level": top,
		"status": STATUS_IDLE, "progress": 0.0, "remaining": 0, "remaining_text": "",
		"effect": effect_text(b.id, b.level) if b.level >= 1 else "Under construction",
		"next": {}, "collect": collect_info(b, t)}
	if b.is_busy():
		var total: int = BuildingData.build_seconds(b.id, b.upgrade_to)
		var left: int = maxi(b.ready_at - t, 0)
		info["status"] = STATUS_BUSY
		info["remaining"] = left
		info["remaining_text"] = duration_text(left)
		info["progress"] = 1.0 if total <= 0 else clampf(1.0 - float(left) / float(total), 0.0, 1.0)
		info["next"] = _entry(state, b.id, b.upgrade_to)
	elif b.level >= top:
		info["status"] = STATUS_MAX
	else:
		info["next"] = _entry(state, b.id, b.level + 1)
	return info


## One buildable step: building `id` up to `level`.
static func _entry(state: HarbourState, id: String, level: int) -> Dictionary:
	var c: Array[int] = BuildingData.cost(id, level)
	return {"id": id, "name": HarbourLayout.NAMES[id], "level": level, "cost": c,
		"cost_text": cost_text(c), "time_text": duration_text(BuildingData.build_seconds(id, level)),
		"effect": effect_text(id, level),
		"affordable": state.gold >= c[0] and state.wood >= c[1] and state.fish >= c[2]}


## For a producer at level 1+: available (something stored), stored, cap,
## resource ("wood"/"fish") and a button label; the stored amount is projected
## to `t` without changing the building. Others: resource "" and not available.
static func collect_info(b: HarbourBuilding, t: int) -> Dictionary:
	var none: Dictionary = {"available": false, "stored": 0, "cap": 0, "resource": "", "label": ""}
	if not BuildingData.is_producer(b.id) or b.level < 1:
		return none
	var copy := HarbourBuilding.new()
	copy.id = b.id
	copy.level = b.level
	copy.since = b.since
	copy.stored = b.stored
	copy.settle(t)
	var res: String = BuildingData.PRODUCES[b.id]
	return {"available": copy.stored > 0, "stored": copy.stored,
		"cap": BuildingData.storage_cap(b.id, b.level), "resource": res,
		"label": "Collect %d %s" % [copy.stored, res]}


static func effect_text(id: String, level: int) -> String:
	if BuildingData.is_producer(id):
		return "1 %s every %s, stores %d" % [BuildingData.PRODUCES[id],
			duration_text(BuildingData.seconds_per_unit(id, level)), BuildingData.storage_cap(id, level)]
	return (EFFECTS[id] as Array)[level - 1]


## "10 gold, 12 wood, 4 fish" (zero parts left out), "Free" when all zero.
static func cost_text(c: Array[int]) -> String:
	var parts: Array[String] = []
	var names: Array[String] = ["gold", "wood", "fish"]
	for i: int in 3:
		if c[i] > 0:
			parts.append("%d %s" % [c[i], names[i]])
	return ", ".join(parts) if not parts.is_empty() else "Free"


## "instant", "45 s", "2 min", "2 min 30 s", "1 h 5 min".
static func duration_text(seconds: int) -> String:
	if seconds <= 0:
		return "instant"
	if seconds < 60:
		return "%d s" % seconds
	if seconds < 3600:
		var m: int = seconds / 60
		return "%d min" % m if seconds % 60 == 0 else "%d min %d s" % [m, seconds % 60]
	var h: int = seconds / 3600
	var rest: int = (seconds % 3600) / 60
	return "%d h" % h if rest == 0 else "%d h %d min" % [h, rest]


## Player-facing text for a HarbourRules error code.
static func error_text(code: String) -> String:
	match code:
		HarbourRules.NOT_ENOUGH_RESOURCES:
			return "Not enough resources"
		HarbourRules.UNDER_CONSTRUCTION:
			return "Already being built"
		HarbourRules.MAX_LEVEL:
			return "Already at the top level"
		CosmeticRules.ALREADY_OWNED:
			return "You already own that"
		CosmeticRules.NOT_OWNED:
			return "Buy it first"
		HarbourRules.PLOT_OCCUPIED:
			return "Something already stands there"
		_:
			return "Cannot do that (%s)" % code
