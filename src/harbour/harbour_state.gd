class_name HarbourState
extends RefCounted
## Persistent harbour: stock, buildings, time bookkeeping and cosmetics
## (docs/specs/m5.md "Data model"). Plots are derived from the buildings (each
## building records its plot; plots are unique).

const DEFAULT_FLAG: String = CosmeticData.DEFAULT_FLAG
const DEFAULT_SAIL: String = CosmeticData.DEFAULT_SAIL

var gold: int = 0
var wood: int = 0
var fish: int = 0
## Keyed by building id; at most one building per type.
var buildings: Dictionary[String, HarbourBuilding] = {}
## The latest `now` the state has processed (whole Unix seconds).
var last_seen: int = 0
var last_credited_serial: int = 0
var owned_cosmetics: Array[String] = [DEFAULT_FLAG, DEFAULT_SAIL]
var flag: String = DEFAULT_FLAG
var sail: String = DEFAULT_SAIL
## Decoration plot (7 or 8) -> owned statue id; a statue stands on at most one plot.
var statues: Dictionary[int, String] = {}


## 20 gold, 10 wood, 0 fish, Dock level 1 on plot 0, no other building.
static func new_game() -> HarbourState:
	var s := HarbourState.new()
	s.gold = 20
	s.wood = 10
	var dock := HarbourBuilding.new()
	dock.id = BuildingData.DOCK
	dock.plot = 0
	dock.level = 1
	s.buildings[dock.id] = dock
	return s


## The building on `plot`, or null.
func building_on_plot(plot: int) -> HarbourBuilding:
	for b: HarbourBuilding in buildings.values():
		if b.plot == plot:
			return b
	return null


## The 9 plots as building ids ("" when empty).
func plots() -> Array[String]:
	var out: Array[String] = []
	out.resize(BuildingData.PLOT_COUNT)
	out.fill("")
	for b: HarbourBuilding in buildings.values():
		out[b.plot] = b.id
	return out


## Current level of a building (0 when absent or under first construction).
func level_of(id: String) -> int:
	var b: HarbourBuilding = buildings.get(id, null)
	return b.level if b != null else 0


## Adds to the stock, each resource clamped to 0..RESOURCE_MAX (the excess is lost).
func add_stock(add_gold: int, add_wood: int, add_fish: int) -> void:
	gold = clampi(gold + add_gold, 0, BuildingData.RESOURCE_MAX)
	wood = clampi(wood + add_wood, 0, BuildingData.RESOURCE_MAX)
	fish = clampi(fish + add_fish, 0, BuildingData.RESOURCE_MAX)


## Time as every command sees it: never earlier than last_seen.
func effective_time(now: int) -> int:
	return maxi(now, last_seen)


## Completes every build with ready_at <= t (t = max(now, last_seen)) in order
## of ready_at, ties by building id, then sets last_seen = t. Idempotent; a
## clock that went backwards passes no time.
func advance(now: int) -> void:
	var t: int = effective_time(now)
	var due: Array[HarbourBuilding] = []
	for b: HarbourBuilding in buildings.values():
		if b.is_busy() and b.ready_at <= t:
			due.append(b)
	due.sort_custom(func(a: HarbourBuilding, b: HarbourBuilding) -> bool:
		return a.ready_at < b.ready_at or (a.ready_at == b.ready_at and a.id < b.id))
	for b: HarbourBuilding in due:
		b.complete()
	last_seen = t


func to_dict() -> Dictionary:
	var bs: Dictionary = {}
	var ids: Array = buildings.keys()
	ids.sort()
	for id: Variant in ids:
		bs[id] = buildings[id].to_dict()
	return {"gold": gold, "wood": wood, "fish": fish, "buildings": bs,
		"last_seen": last_seen, "last_credited_serial": last_credited_serial,
		"owned_cosmetics": owned_cosmetics.duplicate(), "flag": flag, "sail": sail,
		"statues": _statues_dict()}


## Statues keyed by the plot number as a string ("7", "8"), as JSON keeps keys.
func _statues_dict() -> Dictionary:
	var out: Dictionary = {}
	var plots_used: Array = statues.keys()
	plots_used.sort()
	for p: int in plots_used:
		out[str(p)] = statues[p]
	return out


## Null on any malformed or out-of-range field: resources outside
## 0..RESOURCE_MAX, an invalid building record (see HarbourBuilding.from_dict),
## a key not matching its record id, two buildings on one plot, no Dock,
## since > last_seen, negative last_seen or last_credited_serial, owned
## cosmetics not unique catalog ids, the default flag or sail not owned, a
## selected flag/sail not owned or of the wrong kind, or statues not keyed by
## "7"/"8", not owned statues, or one statue on two plots.
static func from_dict(d: Dictionary) -> HarbourState:
	var s := HarbourState.new()
	for key: String in ["gold", "wood", "fish"]:
		if not HarbourDict.has_int_in(d, key, 0, BuildingData.RESOURCE_MAX):
			return null
	for key: String in ["last_seen", "last_credited_serial"]:
		if not HarbourDict.has_int_in(d, key, 0, int(HarbourDict.MAX_EXACT)):
			return null
	s.gold = int(d["gold"])
	s.wood = int(d["wood"])
	s.fish = int(d["fish"])
	s.last_seen = int(d["last_seen"])
	s.last_credited_serial = int(d["last_credited_serial"])
	if not _read_buildings(s, d.get("buildings", null)):
		return null
	if not _read_cosmetics(s, d):
		return null
	return s


static func _read_buildings(s: HarbourState, v: Variant) -> bool:
	if not v is Dictionary:
		return false
	var used_plots: Dictionary = {}
	for key: Variant in v:
		var rec: Variant = v[key]
		if not key is String or not rec is Dictionary:
			return false
		var b: HarbourBuilding = HarbourBuilding.from_dict(rec)
		if b == null or b.id != key or used_plots.has(b.plot):
			return false
		if BuildingData.is_producer(b.id) and b.since > s.last_seen:
			return false
		used_plots[b.plot] = true
		s.buildings[b.id] = b
	return s.buildings.has(BuildingData.DOCK)


static func _read_cosmetics(s: HarbourState, d: Dictionary) -> bool:
	var owned: Variant = d.get("owned_cosmetics", null)
	var f: Variant = d.get("flag", null)
	var sl: Variant = d.get("sail", null)
	if not owned is Array or not f is String or not sl is String:
		return false
	var list: Array[String] = []
	for item: Variant in owned:
		if not item is String or list.has(item) or not CosmeticData.exists(item):
			return false
		list.append(item)
	if not list.has(DEFAULT_FLAG) or not list.has(DEFAULT_SAIL):
		return false
	if not list.has(f) or not list.has(sl):
		return false
	if not CosmeticData.is_kind(f, CosmeticData.FLAG) or not CosmeticData.is_kind(sl, CosmeticData.SAIL):
		return false
	s.owned_cosmetics = list
	s.flag = f
	s.sail = sl
	return _read_statues(s, d.get("statues", null))


static func _read_statues(s: HarbourState, v: Variant) -> bool:
	if not v is Dictionary:
		return false
	for key: Variant in v:
		var item: Variant = v[key]
		if not key is String or not item is String or not (key as String).is_valid_int():
			return false
		var plot: int = (key as String).to_int()
		if str(plot) != key or not BuildingData.is_decor_plot(plot):
			return false
		if not CosmeticData.is_kind(item, CosmeticData.STATUE) \
				or not s.owned_cosmetics.has(item) or s.statues.values().has(item):
			return false
		s.statues[plot] = item
	return true
