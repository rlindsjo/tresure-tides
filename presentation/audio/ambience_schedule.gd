class_name AmbienceSchedule
extends RefCounted
## Pure timing and randomness for the ambience: how long until the next gull or
## creak, their pitch, and the slow drift of the wind volume. Takes an injected
## RNG, so it is testable.

const GULL_INTERVAL: Vector2 = Vector2(6.0, 20.0)
const CREAK_INTERVAL: Vector2 = Vector2(8.0, 25.0)
const GULL_PITCH: Vector2 = Vector2(0.85, 1.2)
const CREAK_PITCH: Vector2 = Vector2(0.8, 1.2)
const WAVES_DB: float = -14.0
const WIND_DB_MIN: float = -22.0
const WIND_DB_MAX: float = -14.0
const WIND_PERIOD: float = 20.0
const GULL_DB: float = -10.0
const CREAK_DB: float = -18.0


static func next_gull_delay(rng: RandomNumberGenerator) -> float:
	return rng.randf_range(GULL_INTERVAL.x, GULL_INTERVAL.y)


static func next_creak_delay(rng: RandomNumberGenerator) -> float:
	return rng.randf_range(CREAK_INTERVAL.x, CREAK_INTERVAL.y)


static func gull_pitch(rng: RandomNumberGenerator) -> float:
	return rng.randf_range(GULL_PITCH.x, GULL_PITCH.y)


static func creak_pitch(rng: RandomNumberGenerator) -> float:
	return rng.randf_range(CREAK_PITCH.x, CREAK_PITCH.y)


## Pan-like random volume offset for a one-shot, in dB (0 to -6).
static func random_quieter_db(rng: RandomNumberGenerator) -> float:
	return -rng.randf_range(0.0, 6.0)


## Wind volume at `time` seconds: a slow sine between WIND_DB_MIN and WIND_DB_MAX.
static func wind_db(time: float) -> float:
	var t: float = 0.5 - 0.5 * cos(TAU * time / WIND_PERIOD)
	return lerpf(WIND_DB_MIN, WIND_DB_MAX, t)
