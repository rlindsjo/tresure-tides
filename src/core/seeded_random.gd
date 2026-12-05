class_name SeededRandom
extends RefCounted
## Deterministic random source owned by the simulation.
## Same seed gives the same sequence; get_state()/set_state() continue it exactly.

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(seed_value: int = 0) -> void:
	_rng.seed = seed_value


## Restarts the sequence from a seed.
func reset(seed_value: int) -> void:
	_rng.seed = seed_value


## Opaque snapshot of the generator; pass it to set_state() to resume.
func get_state() -> int:
	return _rng.state


func set_state(state: int) -> void:
	_rng.state = state


func randf() -> float:
	return _rng.randf()


func randf_range(from: float, to: float) -> float:
	return _rng.randf_range(from, to)


## Inclusive on both ends.
func randi_range(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


## True with probability p (p <= 0 never, p >= 1 always).
func chance(p: float) -> bool:
	return _rng.randf() < p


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
