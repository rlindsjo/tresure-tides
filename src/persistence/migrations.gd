class_name Migrations
extends RefCounted
## Ordered save migrations. `steps` maps from_version (int) to a Callable that takes
## the save dictionary and returns the dictionary of version from_version + 1.
## Version 1 is the first version, so the table is empty today.

const STEPS: Dictionary = {}


## Runs the chain from `version` up to `current`. Returns {"ok": bool, "data": Dictionary,
## "error": String}; a missing step or a step returning a non-dictionary is "invalid".
## The input dictionary is not modified.
static func migrate(d: Dictionary, version: int, current: int,
		steps: Dictionary = STEPS) -> Dictionary:
	var cur: Dictionary = d.duplicate(true)
	var v: int = version
	while v < current:
		if not steps.has(v):
			return {"ok": false, "data": {}, "error": SaveResult.INVALID}
		if not steps[v] is Callable:
			return {"ok": false, "data": {}, "error": SaveResult.INVALID}
		var step: Callable = steps[v]
		var out: Variant = step.call(cur)
		if not out is Dictionary:
			return {"ok": false, "data": {}, "error": SaveResult.INVALID}
		cur = out
		v += 1
		cur["version"] = v
	return {"ok": true, "data": cur, "error": ""}
