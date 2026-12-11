class_name EconomySimulation
extends RefCounted
## Harbour economy model (spec M5 "Economy simulation target"): up to 20 sessions of a
## simple greedy player over the real src/harbour code. Run through
## `tools/simulate.sh --economy`. No wall clock: a FixedClock drives the time.

const VISIT_SECONDS: int = 120
## Pause between a visit's end and the next visit, in minutes, repeated in a cycle.
const PAUSE_MINUTES: Array[int] = [3, 10, 1, 15, 5, 2, 20, 4, 8, 12]
## Voyage mode rotation: VoyageMode indices Sprint 0, Standard 1, Long haul 2.
const MODE_CYCLE: Array[int] = [1, 0, 2, 1, 1, 2, 0, 1]
const MODE_MINUTES: Array[int] = [5, 10, 15]
## Player value plus placement bonus per mode [gold, wood, fish] [start].
const REWARDS: Array = [[14, 5, 5], [29, 10, 10], [44, 15, 15]]
## Buy order: the first affordable next level, repeated until nothing is affordable.
const BUY_ORDER: Array[String] = [BuildingData.LUMBER_CAMP, BuildingData.FISHERY,
	BuildingData.DOCK, BuildingData.TAVERN, BuildingData.SHIPYARD,
	BuildingData.LIGHTHOUSE, BuildingData.MAP_MAKER]
## Variants: name, reward percent, gap percent, min hours, max hours, max sessions.
const VARIANTS: Array = [
	["base", 100, 100, 5.0, 8.0, 20],
	["rewards x1.2", 120, 100, 4.0, 99.0, 20],
	["rewards x0.8", 80, 100, 0.0, 10.0, 28],
	["gaps x0.8", 100, 80, 4.0, 9.0, 20],
	["gaps x1.25", 100, 125, 4.0, 9.0, 20],
]


## One player run. Returns {sessions_used, t_full (seconds, -1 if never), complete,
## at_cap_visits, levels}.
static func run_player(reward_percent: int, gap_percent: int, max_sessions: int) -> Dictionary:
	var state: HarbourState = HarbourState.new_game()
	var clock := FixedClock.new(0)
	var next_plot: int = 1
	var t_full: int = -1
	var at_cap: int = 0
	var used: int = 0
	var last_ready: int = 0
	var prev_mode: int = -1
	for k: int in max_sessions:
		used = k + 1
		if k > 0:
			var gap: int = (MODE_MINUTES[prev_mode] * 60 + VISIT_SECONDS
				+ PAUSE_MINUTES[(k - 1) % PAUSE_MINUTES.size()] * 60) * gap_percent / 100
			clock.advance_by(gap)
		var now: int = clock.now()
		state.advance(now)
		at_cap += _count_capped(state)
		for id: String in BuildingData.PRODUCERS:
			if state.level_of(id) >= 1:
				HarbourRules.collect(state, CollectCommand.make(id, now))
		if prev_mode >= 0:
			_credit(state, prev_mode, reward_percent)
		var bought: bool = true
		while bought:
			bought = false
			for id: String in BUY_ORDER:
				var plot: int = next_plot
				var existing: HarbourBuilding = state.buildings.get(id, null)
				if existing != null:
					plot = existing.plot
				if HarbourRules.build(state, BuildCommand.make(id, plot, now)) == HarbourRules.OK:
					if existing == null:
						next_plot += 1
					var b: HarbourBuilding = state.buildings[id]
					last_ready = maxi(last_ready, b.ready_at if b.is_busy() else now)
					bought = true
					break
		if _all_max(state):
			t_full = last_ready
			break
		prev_mode = MODE_CYCLE[k % MODE_CYCLE.size()]
		# Feeding the crew at voyage start: a policy that always feeds when it can
		# (the stock never goes below 0; an unfed crew would only lose perks).
		if state.level_of(BuildingData.TAVERN) >= 1:
			state.fish = maxi(0, state.fish - HarbourEffects.feed_cost(prev_mode))
	var levels: int = 0
	for id: String in BuildingData.IDS:
		var b: HarbourBuilding = state.buildings.get(id, null)
		if b != null:
			levels += b.upgrade_to if b.is_busy() else b.level
	return {"sessions_used": used, "t_full": t_full, "complete": t_full >= 0,
		"at_cap_visits": at_cap, "levels": levels, "last_visit": clock.now()}


## Credits one voyage's reward; gold scaled by the dock trade fee (trade is ~30% of gold).
static func _credit(state: HarbourState, mode: int, reward_percent: int) -> void:
	var r: Array = REWARDS[mode]
	var fee: int = HarbourEffects.TRADE_FEE_BY_DOCK[state.level_of(BuildingData.DOCK)]
	var gold: int = int(r[0]) * reward_percent / 100
	gold = gold * (100 + 30 * (fee - 100) / 100) / 100
	state.add_stock(gold, int(r[1]) * reward_percent / 100, int(r[2]) * reward_percent / 100)


## True when every building is at its top level or has that level in progress.
static func _all_max(state: HarbourState) -> bool:
	for id: String in BuildingData.IDS:
		var b: HarbourBuilding = state.buildings.get(id, null)
		if b == null:
			return false
		var target: int = b.upgrade_to if b.is_busy() else b.level
		if target < BuildingData.max_level(id):
			return false
	return true


## Producers sitting at their 8 h storage cap at this visit.
static func _count_capped(state: HarbourState) -> int:
	var n: int = 0
	for id: String in BuildingData.PRODUCERS:
		var b: HarbourBuilding = state.buildings.get(id, null)
		if b == null or b.level < 1:
			continue
		var probe := HarbourBuilding.new()
		probe.id = b.id
		probe.level = b.level
		probe.since = b.since
		probe.stored = b.stored
		probe.settle(state.last_seen)
		if probe.stored >= BuildingData.storage_cap(id, b.level):
			n += 1
	return n


## True when the run completed with t_full inside [min_hours, max_hours].
static func variant_ok(result: Dictionary, min_hours: float, max_hours: float) -> bool:
	if not bool(result["complete"]):
		return false
	var hours: float = float(result["t_full"]) / 3600.0
	return hours >= min_hours and hours <= max_hours


static func total_levels() -> int:
	var n: int = 0
	for id: String in BuildingData.IDS:
		n += BuildingData.max_level(id)
	return n


## Runs every variant; returns {text, ok}.
static func run_all() -> Dictionary:
	var lines: PackedStringArray = ["Economy simulation (greedy player, FixedClock)"]
	var all_ok: bool = true
	for v: Array in VARIANTS:
		var res: Dictionary = run_player(int(v[1]), int(v[2]), int(v[5]))
		var ok: bool = variant_ok(res, float(v[3]), float(v[4]))
		all_ok = all_ok and ok
		var hours: String = "never" if not bool(res["complete"]) \
			else "%.2f h" % (float(res["t_full"]) / 3600.0)
		lines.append("%-13s full upgrade %s after %d sessions (window %.1f-%.1f h), levels built or building %d/%d, "
			% [v[0], hours, int(res["sessions_used"]), float(v[3]), float(v[4]),
				int(res["levels"]), total_levels()]
			+ "last visit at %.2f h, " % (float(res["last_visit"]) / 3600.0)
			+ "visits at 8 h cap %d: %s" % [int(res["at_cap_visits"]), "OK" if ok else "FAIL"])
	lines.append("ECONOMY %s" % ("OK" if all_ok else "FAIL"))
	return {"text": "\n".join(lines), "ok": all_ok}
