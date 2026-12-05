class_name LcFixtureRng
extends Object
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
func roll() -> float:
	rng.seed = 5
	return rng.randf() + rng.randf_range(0.0, 1.0)
