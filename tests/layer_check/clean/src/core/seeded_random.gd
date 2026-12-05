class_name LcFixtureSeededRandom
extends RefCounted
var state: int = 1
func randf() -> float:
	return 0.5
func randi_range(a: int, b: int) -> int:
	return a
static func shuffle(items: Array) -> void:
	pass
func pick_random(items: Array):
	return items[0]
func use(rng: LcFixtureSeededRandom, items: Array):
	rng.shuffle(items)
	var x = rng.pick_random(items)
	var y = rng.randf()
