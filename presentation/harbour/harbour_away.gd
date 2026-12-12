class_name HarbourAway
extends RefCounted
## "While you were away": what happened in the harbour between state.last_seen
## and `now`. Pure; works on copies and never changes the state.

## Shorter absences report nothing.
const MIN_SECONDS: int = 60

var seconds: int = 0
## Finished builds in completion order: {name, level}.
var builds: Array[Dictionary] = []
## Units produced, waiting in the producers to be collected.
var wood: int = 0
var fish: int = 0


## Null when away less than MIN_SECONDS or nothing happened.
static func since(state: HarbourState, now: int) -> HarbourAway:
	var away := HarbourAway.new()
	away.seconds = state.effective_time(now) - state.last_seen
	if away.seconds < MIN_SECONDS:
		return null
	var before: HarbourState = HarbourState.from_dict(state.to_dict())
	var after: HarbourState = HarbourState.from_dict(state.to_dict())
	if before == null or after == null:
		return null
	after.advance(now)
	away._add_builds(before, after.last_seen)
	for id: String in BuildingData.PRODUCERS:
		if after.buildings.has(id):
			var made: int = maxi(_stored(after, id) - _stored(before, id), 0)
			if BuildingData.PRODUCES[id] == "wood":
				away.wood += made
			else:
				away.fish += made
	if away.builds.is_empty() and away.wood == 0 and away.fish == 0:
		return null
	return away


## Appends a later absence to this one.
func merge(later: HarbourAway) -> void:
	seconds += later.seconds
	builds.append_array(later.builds)
	wood += later.wood
	fish += later.fish


func lines() -> Array[String]:
	var out: Array[String] = []
	for build: Dictionary in builds:
		out.append("%s is now Lv %d" % [build["name"], build["level"]])
	if wood > 0:
		out.append("+%d wood ready to collect" % wood)
	if fish > 0:
		out.append("+%d fish ready to collect" % fish)
	return out


## The same order as HarbourState.advance: by ready_at, then id.
func _add_builds(state: HarbourState, until: int) -> void:
	var due: Array[HarbourBuilding] = []
	for b: HarbourBuilding in state.buildings.values():
		if b.is_busy() and b.ready_at <= until:
			due.append(b)
	due.sort_custom(func(a: HarbourBuilding, b: HarbourBuilding) -> bool:
		return a.ready_at < b.ready_at or (a.ready_at == b.ready_at and a.id < b.id))
	for b: HarbourBuilding in due:
		builds.append({"name": HarbourLayout.NAMES[b.id], "level": b.upgrade_to})


## Units waiting in producer `id` as of the state's last_seen.
static func _stored(state: HarbourState, id: String) -> int:
	return HarbourPanelState.collect_info(state.buildings[id], state.last_seen)["stored"]
