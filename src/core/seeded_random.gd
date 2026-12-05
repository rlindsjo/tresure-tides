class_name SeededRandom
extends RefCounted
## Deterministic random source owned by the simulation.
## Same seed gives the same sequence; get_state()/set_state() continue it exactly.

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _seed: int = 0


func _init(seed_value: int = 0) -> void:
	_seed = seed_value
	_rng.seed = seed_value


## Restarts the sequence from a seed.
func reset(seed_value: int) -> void:
	_seed = seed_value
	_rng.seed = seed_value


## Opaque snapshot of the generator; pass it to set_state() to resume.
func get_state() -> int:
	return _rng.state


func set_state(state: int) -> void:
	_rng.state = state


## Serialisable snapshot. The 64-bit state is a String because JSON numbers
## are doubles and would lose precision.
func to_dict() -> Dictionary:
	return {"seed": str(_seed), "state": str(_rng.state)}


## Returns null if "seed" or "state" is present but not an integer (or integer String).
## Without "state" the sequence starts fresh from the seed.
static func from_dict(d: Dictionary) -> SeededRandom:
	var seed_text: String = str(d.get("seed", "0"))
	if not seed_text.is_valid_int():
		return null
	var r := SeededRandom.new(seed_text.to_int())
	if d.has("state"):
		var state_text: String = str(d["state"])
		if not state_text.is_valid_int():
			return null
		r.set_state(state_text.to_int())
	return r


func randf() -> float:
	return _rng.randf()


func randf_range(from: float, to: float) -> float:
	return _rng.randf_range(from, to)


## Inclusive on both ends.
func randi_range(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


## True with probability p (p <= 0 never, p >= 1 always).
## Always draws exactly one number, so the draw count does not depend on p.
func chance(p: float) -> bool:
	var r: float = _rng.randf()
	return p >= 1.0 or r < p


## Returns a random element, or null for an empty array.
func pick(items: Array) -> Variant:
	if items.is_empty():
		return null
	return items[_rng.randi_range(0, items.size() - 1)]


## Shuffles in place (Fisher-Yates) using this generator.
func shuffle(items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Variant = items[i]
		items[i] = items[j]
		items[j] = tmp
