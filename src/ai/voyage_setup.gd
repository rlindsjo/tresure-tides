class_name VoyageSetup
extends RefCounted
## The captain setup of a voyage as a plain serialisable list of dictionaries
## (spec M3 T11), one per slot: controller ("human" or "ai"), personality,
## difficulty and name. Personality and difficulty matter only for AI slots
## (they are "" for a human).

const HUMAN: String = "human"
const AI: String = "ai"
## The AI personalities of the default setup, in slot order (rivals 1, 2, 3).
const DEFAULT_ROTATION: Array[String] = ["trader", "bully", "turtle"]


## Slot 0 human, every other slot an AI at `difficulty`, personalities rotating.
static func default_setup(captain_count: int,
		difficulty: String = Difficulty.NORMAL) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot: int in captain_count:
		if slot == 0:
			out.append(human("You"))
			continue
		var personality: String = DEFAULT_ROTATION[(slot - 1) % DEFAULT_ROTATION.size()]
		out.append(ai(personality, difficulty))
	return out


## Everybody human: no AI at all (today's behaviour).
static func all_human(captain_count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot: int in captain_count:
		out.append(human("Captain %d" % (slot + 1)))
	return out


static func human(name: String) -> Dictionary:
	return {"controller": HUMAN, "personality": "", "difficulty": "", "name": name}


## An AI slot named after the roster entry of its personality.
static func ai(personality: String, difficulty: String) -> Dictionary:
	var entry: Dictionary = CaptainRoster.for_personality(personality)
	return {"controller": AI, "personality": personality, "difficulty": difficulty,
		"name": entry.get("name", personality)}


## Empty if `setup` is valid for `captain_count` slots, else what is wrong.
static func error(setup: Array, captain_count: int) -> String:
	if setup.size() != captain_count:
		return "setup has %d slots, expected %d" % [setup.size(), captain_count]
	for slot: int in setup.size():
		var e: Variant = setup[slot]
		if not e is Dictionary:
			return "slot %d is not a dictionary" % slot
		for key: String in ["controller", "personality", "difficulty", "name"]:
			if not (e as Dictionary).get(key, null) is String:
				return "slot %d has no string %s" % [slot, key]
		if e["controller"] == HUMAN:
			continue
		if e["controller"] != AI:
			return "slot %d has unknown controller %s" % [slot, e["controller"]]
		if not Personality.is_known(e["personality"]):
			return "slot %d has unknown personality %s" % [slot, e["personality"]]
		if not Difficulty.is_valid(e["difficulty"]):
			return "slot %d has unknown difficulty %s" % [slot, e["difficulty"]]
	return ""


static func is_valid(setup: Array, captain_count: int) -> bool:
	return error(setup, captain_count) == ""
