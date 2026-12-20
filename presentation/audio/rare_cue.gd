class_name RareCue
extends RefCounted
## Decides whether a rare sound plays: a chance per request, and never again
## within a cooldown. Pure; the random generator and the clock (seconds) are
## given in, and the generator is presentation-only, never the sim's.

var rng: RandomNumberGenerator
var chance: float
var cooldown: float
var _last_play: float = -INF


func _init(new_rng: RandomNumberGenerator, new_chance: float, new_cooldown: float) -> void:
	rng = new_rng
	chance = new_chance
	cooldown = new_cooldown


## True if the cue should play now (`now` in seconds); records it when so.
func should_play(now: float) -> bool:
	if now - _last_play < cooldown:
		return false
	if rng.randf() >= chance:
		return false
	_last_play = now
	return true
