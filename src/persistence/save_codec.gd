class_name SaveCodec
extends RefCounted
## Save text <-> dictionary (docs/specs/m5.md "Save format and migrations").
## A save is {"version", "profile", "harbour"}.

const CURRENT_VERSION: int = 1


static func new_save(created_at: int, chart_seed: int = 0) -> Dictionary:
	return {"version": CURRENT_VERSION,
		"profile": Profile.new_profile(created_at, chart_seed),
		"harbour": HarbourState.new_game().to_dict()}


## Stable text: keys sorted, whole numbers as ints.
static func encode(save: Dictionary) -> String:
	return JSON.stringify(_normalise(save), "", true)


## Parse, migrate with `steps` (default: the real table), validate profile and
## harbour. `current` is injectable for tests.
static func decode(text: String, steps: Dictionary = Migrations.STEPS,
		current: int = CURRENT_VERSION) -> SaveResult:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return SaveResult.failure(SaveResult.CORRUPT)
	var d: Dictionary = _normalise(json.data)
	if not d.has("version") or not d["version"] is int or int(d["version"]) < 0:
		return SaveResult.failure(SaveResult.INVALID)
	var version: int = d["version"]
	if version > current:
		return SaveResult.failure(SaveResult.TOO_NEW)
	var m: Dictionary = Migrations.migrate(d, version, current, steps)
	if not m["ok"]:
		return SaveResult.failure(m["error"])
	var out: Dictionary = _normalise(m["data"])
	if not Profile.is_valid(out.get("profile", null)):
		return SaveResult.failure(SaveResult.INVALID)
	var h: Variant = out.get("harbour", null)
	if not h is Dictionary or HarbourState.from_dict(h) == null:
		return SaveResult.failure(SaveResult.INVALID)
	return SaveResult.success(out)


## Whole-number floats (what JSON parsing gives) become ints, recursively.
static func _normalise(v: Variant) -> Variant:
	if v is Dictionary:
		var out: Dictionary = {}
		for k: Variant in v:
			out[k] = _normalise(v[k])
		return out
	if v is Array:
		var arr: Array = []
		for x: Variant in v:
			arr.append(_normalise(x))
		return arr
	if v is float and HarbourDict.is_int(v):
		return int(v)
	return v
