class_name Personality
extends RefCounted
## Data only: the weights that tune an AI captain's scoring. Each weight is in
## 0..2 and 1.0 is neutral. DEFAULT is the neutral set (but it does not explore,
## so framework tests on small maps see loot options only); the five personalities
## (spec M3 T9, all start values, logged in decisions.md) are in SETS.

const WEIGHT_NAMES: Array[String] = [
	"value", "distance_k", "risk", "bank_urgency", "raid_merchant", "chase_rival",
	"guard_port", "grab_dropped", "explore", "claim", "expansion", "port_safety_care",
]
const MIN_WEIGHT: float = 0.0
const MAX_WEIGHT: float = 2.0

const NAMES: Array[String] = ["trader", "bully", "explorer", "opportunist", "turtle"]

const DEFAULT: Dictionary = {
	"value": 1.0, "distance_k": 1.0, "risk": 1.0, "bank_urgency": 1.0,
	"raid_merchant": 1.0, "chase_rival": 1.0, "guard_port": 1.0, "grab_dropped": 1.0,
	"explore": 0.0, "claim": 1.0, "expansion": 1.0, "port_safety_care": 1.0,
}

## Special rules beyond the weights (not clamped; read with `rule`):
## "raid_min_port_distance": raid a merchant only when it is farther than this
## many tiles from every own port (0 = no limit); "raid_rival_port_bonus":
## multiplier on a raid's value when the merchant is within RIVAL_PORT_TILES of
## a rival's port (above 1 it also raids with a full hold, to hurt the rival's
## port safety); "chase_richest": chase only the rival with the most cargo;
## "bank_min_load": gold-equivalents a ship carries before it heads home to
## bank (OptionScorer.BANK_MIN_LOAD when missing; M3-T19, start value).
const RIVAL_PORT_TILES: float = 8.0

const SETS: Dictionary = {
	"trader": {
		"value": 1.0, "distance_k": 1.0, "risk": 1.0, "bank_urgency": 1.2,
		"raid_merchant": 0.0, "chase_rival": 0.2, "guard_port": 1.2, "grab_dropped": 0.8,
		"explore": 0.6, "claim": 1.6, "expansion": 1.5, "port_safety_care": 1.5,
	},
	"bully": {
		"value": 1.0, "distance_k": 0.8, "risk": 0.5, "bank_urgency": 0.6,
		"raid_merchant": 1.8, "chase_rival": 1.6, "guard_port": 0.3, "grab_dropped": 0.8,
		"explore": 0.4, "claim": 0.6, "expansion": 0.5, "port_safety_care": 0.2,
		"chase_richest": true,
	},
	"explorer": {
		"value": 1.0, "distance_k": 0.6, "risk": 0.8, "bank_urgency": 0.8,
		"raid_merchant": 0.6, "chase_rival": 0.3, "guard_port": 0.2, "grab_dropped": 0.6,
		"explore": 1.8, "claim": 1.0, "expansion": 1.0, "port_safety_care": 0.6,
		"raid_min_port_distance": 12.0,
	},
	"opportunist": {
		"value": 1.0, "distance_k": 1.0, "risk": 0.9, "bank_urgency": 1.0,
		"raid_merchant": 1.5, "chase_rival": 0.9, "guard_port": 0.5, "grab_dropped": 1.8,
		"explore": 0.8, "claim": 0.9, "expansion": 0.8, "port_safety_care": 0.4,
		"raid_rival_port_bonus": 1.5,
	},
	"turtle": {
		"value": 1.0, "distance_k": 1.2, "risk": 1.5, "bank_urgency": 1.6,
		"raid_merchant": 0.2, "chase_rival": 0.8, "guard_port": 1.8, "grab_dropped": 0.8,
		"explore": 0.4, "claim": 1.2, "expansion": 1.3, "port_safety_care": 1.5,
		"bank_min_load": 2.0,  # Cautious Cora banks often
	},
}


## The weight `name` in `weights`, clamped to 0..2; 1.0 if missing.
static func weight(weights: Dictionary, name: String) -> float:
	return clampf(float(weights.get(name, 1.0)), MIN_WEIGHT, MAX_WEIGHT)


## A special rule value, or `fallback` when the set does not have it.
static func rule(weights: Dictionary, name: String, fallback: Variant) -> Variant:
	return weights.get(name, fallback)


## True for a known personality name.
static func is_known(name: String) -> bool:
	return SETS.has(name)


## A copy of the weight set of personality `name`; empty for an unknown name.
static func by_name(name: String) -> Dictionary:
	if not SETS.has(name):
		return {}
	return (SETS[name] as Dictionary).duplicate()
