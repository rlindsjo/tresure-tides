class_name CaptainRoster
extends RefCounted
## The five AI captains (placeholder names per docs/design.md "AI captains").
## Data only: name, personality (a Personality.NAMES entry) and flag colour.

const ENTRIES: Array[Dictionary] = [
	{"name": "Merchant Molly", "personality": "trader", "colour": Color(0.95, 0.75, 0.20)},
	{"name": "Barnacle Bob", "personality": "bully", "colour": Color(0.85, 0.20, 0.20)},
	{"name": "Captain Compass", "personality": "explorer", "colour": Color(0.25, 0.60, 0.90)},
	{"name": "Sly Sal", "personality": "opportunist", "colour": Color(0.60, 0.35, 0.80)},
	{"name": "Cautious Cora", "personality": "turtle", "colour": Color(0.30, 0.75, 0.40)},
]


## The roster entry for a personality, or an empty dictionary.
static func for_personality(personality: String) -> Dictionary:
	for e: Dictionary in ENTRIES:
		if e["personality"] == personality:
			return e
	return {}
