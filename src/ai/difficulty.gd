class_name Difficulty
extends RefCounted
## Data only: the three AI difficulty levels (spec M3 T10, start values logged in
## decisions.md). A level changes how the captain decides, never the sim rules:
## ships are never faster.

const EASY: String = "easy"
const NORMAL: String = "normal"
const HARD: String = "hard"
const NAMES: Array[String] = ["easy", "normal", "hard"]

## reaction_ticks: a new best option must stay best this long before the order
## changes. aim_error: maximum aim offset in tiles. second_best: chance per new
## choice of taking the second-best option.
const LEVELS: Dictionary = {
	"easy": {"reaction_ticks": 20, "aim_error": 1.2, "second_best": 0.25},
	"normal": {"reaction_ticks": 10, "aim_error": 0.6, "second_best": 0.10},
	"hard": {"reaction_ticks": 4, "aim_error": 0.2, "second_best": 0.03},
}
## No level set: no delay, no error, no second-best (framework tests).
const NONE: Dictionary = {"reaction_ticks": 0, "aim_error": 0.0, "second_best": 0.0}


static func is_valid(level: String) -> bool:
	return LEVELS.has(level)


## The level's data; the empty name gives NONE; an unknown name is an error.
static func by_name(level: String) -> Dictionary:
	if level == "":
		return NONE.duplicate()
	assert(LEVELS.has(level), "unknown difficulty: %s" % level)
	return (LEVELS.get(level, NONE) as Dictionary).duplicate()


## A deterministic offset uniform over the disc of radius `max_error`, from `rng`.
## Always draws twice so the stream does not depend on the error size.
static func aim_offset(rng: SeededRandom, max_error: float) -> Vector2:
	var angle: float = rng.randf() * TAU
	var radius: float = sqrt(rng.randf()) * max_error
	return Vector2(cos(angle), sin(angle)) * radius
