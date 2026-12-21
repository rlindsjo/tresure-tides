class_name Simulation
extends RefCounted
## AI-vs-AI voyage simulation for tools/simulate.sh (spec M3 T12). Pure logic, no
## printing: `run_voyage` plays one all-AI voyage and returns a record,
## `summarize` folds records into per-mode statistics, `format` makes the text.
##
## Income classes (1 per item):
##   trade = island income + merchant payouts paid to the captain's ports
##   raid  = dropped crates grabbed that were knocked off a ship or merchant
## Everything else a captain banks (crates, wrecks, treasure) is "other".

const MODES: Array[float] = [300.0, 600.0, 900.0]
const DEFAULT_CAPTAINS: int = 4
const BANK_WINDOW_SECONDS: float = 300.0


## Personalities for `captains` slots in voyage number `index`: a rotation of
## Personality.NAMES so every personality meets every slot over many voyages.
static func personalities_for(index: int, captains: int) -> Array[String]:
	var out: Array[String] = []
	for slot: int in captains:
		out.append(Personality.NAMES[(index + slot) % Personality.NAMES.size()])
	return out


static func ai_setup(personalities: Array[String], difficulty: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: String in personalities:
		out.append(VoyageSetup.ai(p, difficulty))
	return out


## Plays one all-AI voyage to its end. Returns {} if the voyage cannot be built.
## Record: mode (seconds), map_seed, sim_seed, refused, captains: Array of
## {slot, personality, value, place, banks, max_fleet, trade, raid, other}.
static func run_voyage(map_seed: int, sim_seed: int, duration_seconds: float,
		personalities: Array[String], difficulty: String) -> Dictionary:
	var captains: int = personalities.size()
	var classes: Array[int] = []
	for i: int in captains:
		classes.append(ShipClass.Kind.SLOOP)
	var av: AiVoyage = AiVoyage.create_from_seed(map_seed, sim_seed, captains,
			duration_seconds, classes, ai_setup(personalities, difficulty))
	if av == null:
		return {}
	var rows: Array[Dictionary] = []
	for slot: int in captains:
		rows.append({"slot": slot, "personality": personalities[slot], "value": 0,
			"place": 0, "banks": 0, "max_fleet": 1, "trade": 0, "raid": 0, "other": 0})
	var state: VoyageState = av.voyage.get_state()
	var slot_of: Dictionary = {}
	for c: Captain in state.captains:
		slot_of[c.id] = c.slot
	var fleet: Dictionary = {}
	var rejected: int = 0  # accepted into the queue, then refused by the sim (order_rejected)
	while not state.ended:
		av.step()
		for e: GameEvent in av.voyage.drain_events():
			if e.type == CommandSystem.EVENT_ORDER_REJECTED:
				rejected += 1
			_count_event(e, rows, slot_of, fleet)
	var result: VoyageResult = VoyageResult.from_state(state)
	for c: Captain in state.captains:
		var row: Dictionary = rows[c.slot]
		var res: Dictionary = result.row_for(c.id)
		row["value"] = res["value"]
		row["place"] = res["place"]
		row["other"] = maxi(0, int(res["value"]) - int(row["trade"]) - int(row["raid"]))
	return {"mode": duration_seconds, "map_seed": map_seed, "sim_seed": sim_seed,
		"refused": av.refused_ai_commands + rejected, "captains": rows}


static func _count_event(e: GameEvent, rows: Array[Dictionary], slot_of: Dictionary,
		fleet: Dictionary) -> void:
	var cid: int = int(e.data.get("captain_id", -1))
	if not slot_of.has(cid):
		return
	var row: Dictionary = rows[slot_of[cid]]
	match e.type:
		BankingSystem.EVENT_BANKING_DONE:
			row["banks"] += 1
		IncomeSystem.EVENT_ISLAND_INCOME:
			row["trade"] += int(e.data.get("gold", 0))
		MerchantSystem.EVENT_MERCHANT_TRADED:
			row["trade"] += int(e.data.get("payout", 0))
		DroppedCrateSystem.EVENT_CRATE_GRABBED:
			if int(e.data.get("source_captain_id", -1)) != cid:
				row["raid"] += 1
		ShipPurchase.EVENT_SHIP_BOUGHT:
			fleet[cid] = int(fleet.get(cid, 1)) + 1
			row["max_fleet"] = maxi(int(row["max_fleet"]), int(fleet[cid]))


## Folds records into {mode seconds: stats}. Per mode: voyages, refused, personalities
## {name: {slots, wins (ties share a win), win_rate, avg_fleet, max_fleet,
## banks_per_5min, trade, raid, other (averages)}}, last_share (mean last/first
## value over voyages whose first place banked something).
static func summarize(records: Array[Dictionary]) -> Dictionary:
	var out: Dictionary = {}
	for rec: Dictionary in records:
		if rec.is_empty():
			continue
		var mode: float = rec["mode"]
		if not out.has(mode):
			out[mode] = {"voyages": 0, "refused": 0, "personalities": {},
				"_share_sum": 0.0, "_share_n": 0}
		var m: Dictionary = out[mode]
		m["voyages"] += 1
		m["refused"] += int(rec["refused"])
		var best: int = 0
		var worst: int = 1 << 60
		var winners: int = 0
		for row: Dictionary in rec["captains"]:
			best = maxi(best, int(row["value"]))
			worst = mini(worst, int(row["value"]))
		for row: Dictionary in rec["captains"]:
			if int(row["value"]) == best:
				winners += 1
		if best > 0:
			m["_share_sum"] += float(worst) / float(best)
			m["_share_n"] += 1
		for row: Dictionary in rec["captains"]:
			var p: Dictionary = m["personalities"].get(row["personality"], {
				"slots": 0, "wins": 0.0, "fleet_sum": 0, "max_fleet": 0, "banks": 0,
				"trade": 0, "raid": 0, "other": 0})
			p["slots"] += 1
			if int(row["value"]) == best:
				p["wins"] += 1.0 / winners
			p["fleet_sum"] += int(row["max_fleet"])
			p["max_fleet"] = maxi(int(p["max_fleet"]), int(row["max_fleet"]))
			p["banks"] += int(row["banks"])
			for k: String in ["trade", "raid", "other"]:
				p[k] += int(row[k])
			m["personalities"][row["personality"]] = p
	for mode: float in out:
		var m: Dictionary = out[mode]
		var windows: float = mode / BANK_WINDOW_SECONDS
		for name: String in m["personalities"]:
			var p: Dictionary = m["personalities"][name]
			var n: float = float(p["slots"])
			m["personalities"][name] = {
				"slots": p["slots"], "wins": p["wins"], "win_rate": p["wins"] / n,
				"avg_fleet": p["fleet_sum"] / n, "max_fleet": p["max_fleet"],
				"banks_per_5min": p["banks"] / n / windows,
				"trade": p["trade"] / n, "raid": p["raid"] / n, "other": p["other"] / n}
		m["last_share"] = m["_share_sum"] / m["_share_n"] if m["_share_n"] > 0 else 0.0
		m.erase("_share_sum")
		m.erase("_share_n")
	return out


## One line of win rate per personality over all modes: total wins / total slots.
static func win_rate_line(summary: Dictionary) -> String:
	var slots: Dictionary = {}
	var wins: Dictionary = {}
	for mode: float in summary:
		var personalities: Dictionary = summary[mode]["personalities"]
		for name: String in personalities:
			slots[name] = int(slots.get(name, 0)) + int(personalities[name]["slots"])
			wins[name] = float(wins.get(name, 0.0)) + float(personalities[name]["wins"])
	var names: Array = slots.keys()
	names.sort()
	var parts: PackedStringArray = []
	for name: String in names:
		parts.append("%s %.1f%%" % [name, 100.0 * wins[name] / slots[name]])
	return "win rate all modes: " + ", ".join(parts)


## The report text for a summary made by `summarize`, ending with `win_rate_line`.
static func format(summary: Dictionary, difficulty: String) -> String:
	var lines: Array[String] = []
	var modes: Array = summary.keys()
	modes.sort()
	for mode: float in modes:
		var m: Dictionary = summary[mode]
		lines.append("== %d min, %d voyages, difficulty %s (refused AI commands: %d)" % [
			int(mode / 60.0), m["voyages"], difficulty, m["refused"]])
		lines.append("%-12s %5s %7s %9s %9s %10s %7s %6s %7s" % ["personality", "slots",
			"win%", "avg fleet", "max fleet", "banks/5min", "trade", "raid", "other"])
		var names: Array = m["personalities"].keys()
		names.sort()
		for name: String in names:
			var p: Dictionary = m["personalities"][name]
			lines.append("%-12s %5d %6.1f%% %9.2f %9d %10.2f %7.1f %6.1f %7.1f" % [name,
				p["slots"], 100.0 * p["win_rate"], p["avg_fleet"], p["max_fleet"],
				p["banks_per_5min"], p["trade"], p["raid"], p["other"]])
		lines.append("last place banks %.1f%% of first place on average" % (100.0 * m["last_share"]))
		lines.append("")
	lines.append(win_rate_line(summary))
	return "\n".join(lines)


## Parses CLI arguments (after "--"). Returns {voyages, seed, difficulty, modes,
## captains, personalities (Array[String], empty = rotate)} or {"error": text}.
static func parse_args(args: PackedStringArray) -> Dictionary:
	var cfg: Dictionary = {"voyages": 20, "seed": 1, "difficulty": Difficulty.NORMAL,
		"modes": MODES.duplicate(), "captains": DEFAULT_CAPTAINS,
		"personalities": [] as Array[String]}
	var i: int = 0
	while i < args.size():
		var key: String = args[i]
		if i + 1 >= args.size():
			return {"error": "%s needs a value" % key}
		var value: String = args[i + 1]
		i += 2
		match key:
			"--voyages", "--seed", "--captains":
				if not value.is_valid_int() or (key != "--seed" and int(value) < 1):
					return {"error": "%s needs a whole number" % key}
				cfg[key.trim_prefix("--")] = int(value)
			"--difficulty":
				if not Difficulty.is_valid(value):
					return {"error": "unknown difficulty %s" % value}
				cfg["difficulty"] = value
			"--modes":
				var modes: Array[float] = []
				for part: String in value.split(","):
					if not part.is_valid_float() or float(part) <= 0.0:
						return {"error": "--modes needs minutes, e.g. 5,10,15"}
					modes.append(float(part) * 60.0)
				cfg["modes"] = modes
			"--personalities":
				var names: Array[String] = []
				for part: String in value.split(","):
					if not Personality.is_known(part):
						return {"error": "unknown personality %s" % part}
					names.append(part)
				cfg["personalities"] = names
			_:
				return {"error": "unknown option %s" % key}
	var pers: Array = cfg["personalities"]
	if not pers.is_empty() and pers.size() != cfg["captains"]:
		return {"error": "--personalities needs exactly %d names" % cfg["captains"]}
	return cfg


## Runs the whole configured simulation and returns the report text.
static func run(cfg: Dictionary) -> String:
	var records: Array[Dictionary] = []
	for mode: float in cfg["modes"]:
		for index: int in int(cfg["voyages"]):
			var pers: Array[String] = []
			pers.assign(cfg["personalities"])
			if pers.is_empty():
				pers = personalities_for(index, cfg["captains"])
			var seed_value: int = int(cfg["seed"]) + index
			records.append(run_voyage(seed_value, seed_value, mode, pers, cfg["difficulty"]))
	return format(summarize(records), cfg["difficulty"])
