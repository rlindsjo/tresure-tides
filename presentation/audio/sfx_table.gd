class_name SfxTable
extends RefCounted
## Pure tables for one-shot sounds: which asset folders a cue draws from, how
## loud it is and how far its pitch may wander. Presentation only.

const SFX_ROOT: String = "res://assets/audio/sfx/"

const FOLDERS: Dictionary = {
	AudioCue.CANNON: ["cannon"],
	AudioCue.HIT: ["splash", "hit"],
	AudioCue.DRENCH: ["drench"],
	AudioCue.BANK: ["bank"],
	AudioCue.CLAIM: ["claim"],
	AudioCue.MERCHANT_TRADE: ["trade"],
	AudioCue.SHIP_SELECT: ["select"],
	AudioCue.SHIP_ORDER: ["order"],
	AudioCue.LOOT_FISH: ["fish"],
	AudioCue.LOOT_TREASURE: ["loot", "bank"],
	AudioCue.BOTTLE: ["fish"],
	AudioCue.ARRR: ["arrr"],
	AudioCue.VICTORY_JINGLE: ["victory"],
}

## Per-cue volume offset in dB.
const VOLUME_DB: Dictionary = {
	AudioCue.CANNON: 0.0,
	AudioCue.HIT: -2.0,
	AudioCue.DRENCH: -2.0,
	AudioCue.BANK: -3.0,
	AudioCue.CLAIM: -2.0,
	AudioCue.MERCHANT_TRADE: -3.0,
	AudioCue.SHIP_SELECT: -8.0,
	AudioCue.SHIP_ORDER: -8.0,
	AudioCue.LOOT_FISH: -4.0,
	AudioCue.LOOT_TREASURE: -3.0,
	AudioCue.BOTTLE: -4.0,
	AudioCue.ARRR: -4.0,
	AudioCue.VICTORY_JINGLE: -4.0,
}

const WIDE_PITCH_CUES: Array[String] = [AudioCue.CANNON, AudioCue.HIT, AudioCue.DRENCH]
const WIDE_PITCH: Vector2 = Vector2(0.90, 1.10)
const NARROW_PITCH: Vector2 = Vector2(0.95, 1.05)
const NO_PITCH: Vector2 = Vector2(1.0, 1.0)
const ARRR_PITCH: Vector2 = Vector2(0.97, 1.03)
const VOLUME_JITTER_DB: float = 1.0


static func folders_for(cue: String) -> Array[String]:
	var out: Array[String] = []
	for folder: String in FOLDERS.get(cue, []):
		out.append(folder)
	return out


static func volume_db(cue: String) -> float:
	return float(VOLUME_DB.get(cue, 0.0))


static func pitch_range(cue: String) -> Vector2:
	if cue == AudioCue.VICTORY_JINGLE:
		return NO_PITCH
	if cue == AudioCue.ARRR:
		return ARRR_PITCH
	return WIDE_PITCH if cue in WIDE_PITCH_CUES else NARROW_PITCH


static func random_pitch(cue: String, rng: RandomNumberGenerator) -> float:
	var range: Vector2 = pitch_range(cue)
	return rng.randf_range(range.x, range.y)


static func random_volume_db(cue: String, rng: RandomNumberGenerator) -> float:
	return volume_db(cue) + rng.randf_range(-VOLUME_JITTER_DB, VOLUME_JITTER_DB)


## Index of a variant out of `count`, never `last` when count > 1; -1 if none.
static func pick_variant(count: int, last: int, rng: RandomNumberGenerator) -> int:
	if count <= 0:
		return -1
	if count == 1:
		return 0
	var pick: int = rng.randi_range(0, count - 2)
	return pick + 1 if pick >= last and last >= 0 else pick
