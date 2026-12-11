class_name HarbourBuilding
extends RefCounted
## One building record. level 0 means under first construction; while work runs
## upgrade_to is the target level and ready_at the completion time (both 0 when
## idle). Producers (lumber camp, fishery) also keep since (start of the
## unsettled time) and stored (units waiting to be collected).

var id: String = ""
var plot: int = 0
var level: int = 0
var upgrade_to: int = 0
var ready_at: int = 0
var since: int = 0
var stored: int = 0


func is_busy() -> bool:
	return upgrade_to != 0


## Settles production up to `t` at the current level (docs/specs/m5.md
## "Production"): whole units move into stored, capped at 8 hours of the
## current rate; stored already above that cap (from a lower level) is kept.
## When t - since reaches the cap, since = t and the overflow and remainder are
## lost; otherwise the remainder carries over. No-op for non-producers, level 0
## or t <= since.
func settle(t: int) -> void:
	if not BuildingData.is_producer(id) or level < 1 or t <= since:
		return
	var spu: int = BuildingData.seconds_per_unit(id, level)
	var elapsed: int = t - since
	var units: int = elapsed / spu  # integer division
	stored = maxi(stored, mini(stored + units, BuildingData.storage_cap(id, level)))
	if elapsed >= BuildingData.PRODUCTION_CAP_SECONDS:
		since = t
	else:
		since += units * spu


## Finishes the running build at ready_at: a producer first settles with its
## old level; a producer's first build starts production at ready_at. Callers
## only call this when is_busy().
func complete() -> void:
	settle(ready_at)
	if level == 0 and BuildingData.is_producer(id):
		since = ready_at
		stored = 0
	level = upgrade_to
	upgrade_to = 0
	ready_at = 0


func to_dict() -> Dictionary:
	var d: Dictionary = {"id": id, "plot": plot, "level": level,
		"upgrade_to": upgrade_to, "ready_at": ready_at}
	if BuildingData.is_producer(id):
		d["since"] = since
		d["stored"] = stored
	return d


## Null on any malformed or out-of-range field. Checks against last_seen are
## done by HarbourState.from_dict.
static func from_dict(d: Dictionary) -> HarbourBuilding:
	var v_id: Variant = d.get("id", null)
	if not v_id is String or not BuildingData.exists(v_id):
		return null
	var b := HarbourBuilding.new()
	b.id = v_id
	var top: int = BuildingData.max_level(b.id)
	if not HarbourDict.has_int_in(d, "plot", 0, BuildingData.FIRST_DECOR_PLOT - 1) \
			or not HarbourDict.has_int_in(d, "level", 0, top) \
			or not HarbourDict.has_int_in(d, "upgrade_to", 0, top) \
			or not HarbourDict.has_int_in(d, "ready_at", 0, int(HarbourDict.MAX_EXACT)):
		return null
	b.plot = int(d["plot"])
	b.level = int(d["level"])
	b.upgrade_to = int(d["upgrade_to"])
	b.ready_at = int(d["ready_at"])
	if b.upgrade_to == 0:
		if b.level == 0 or b.ready_at != 0:
			return null
	elif b.upgrade_to != b.level + 1 or b.ready_at <= 0:
		return null
	if BuildingData.is_producer(b.id):
		if not HarbourDict.has_int_in(d, "since", 0, int(HarbourDict.MAX_EXACT)) \
				or not HarbourDict.has_int_in(d, "stored", 0, int(HarbourDict.MAX_EXACT)):
			return null
		b.since = int(d["since"])
		b.stored = int(d["stored"])
	return b
