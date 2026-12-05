extends RefCounted
# A variable named seed is fine; only Godot's global seed() call is banned.
var seed: int = 42
var rng := RandomNumberGenerator.new()

func reseed(new_seed: int) -> void:
	seed = new_seed
	rng.seed = seed
