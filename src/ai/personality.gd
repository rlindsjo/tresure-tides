class_name Personality
extends RefCounted
## Data only: the weights that tune an AI captain's scoring. Each weight is in
## 0..2 and 1.0 is neutral. T7 ships DEFAULT; the five personalities come in T9.

const WEIGHT_NAMES: Array[String] = [
	"value", "distance_k", "risk", "bank_urgency", "raid_merchant", "chase_rival",
	"guard_port", "grab_dropped", "explore", "claim", "expansion", "port_safety_care",
]
const MIN_WEIGHT: float = 0.0
const MAX_WEIGHT: float = 2.0

const DEFAULT: Dictionary = {
	"value": 1.0, "distance_k": 1.0, "risk": 1.0, "bank_urgency": 1.0,
	"raid_merchant": 1.0, "chase_rival": 1.0, "guard_port": 1.0, "grab_dropped": 1.0,
	"explore": 1.0, "claim": 1.0, "expansion": 1.0, "port_safety_care": 1.0,
}

## Placeholder `expansion` weight per personality until T9 builds the real ones
## (start values, logged in decisions.md). Higher buys and claims sooner.
const EXPANSION_DEFAULTS: Dictionary = {
	"trader": 1.5, "turtle": 1.3, "explorer": 1.0, "opportunist": 0.8, "bully": 0.5,
}


## The weight `name` in `weights`, clamped to 0..2; 1.0 if missing.
static func weight(weights: Dictionary, name: String) -> float:
	return clampf(float(weights.get(name, 1.0)), MIN_WEIGHT, MAX_WEIGHT)
