class_name StateHash
extends RefCounted
## Stable fingerprint of a state dictionary.
##
## Canonical text: dictionary keys sorted recursively, arrays in order, ints as
## ints, floats with "%.9f". An int and a float never hash alike: 1 is "1" and
## 1.0 is "1.000000000", so to_dict() must use the same type for a field
## every time. Vector2/Vector2i hash like [x, y]; packed arrays like arrays.
## Floats differing by less than 5e-10 hash alike (tiny negatives round to 0.0 or
## "-0.000000000"; accepted, not normalised beyond exact -0.0).
## Hash only to_dict() output, never raw JSON.parse_string output (all floats).
## Unsupported types (Object, Vector3, Color, ...) do not crash and do not push
## errors (tests treat errors as failures); they canonicalise to the marker
## "!unsupported(<type id>)" (see UNSUPPORTED_PREFIX), which tests can detect
## with canonical().
const UNSUPPORTED_PREFIX: String = "!unsupported("


## True if d contains a type that cannot be hashed (see UNSUPPORTED_PREFIX).
## Determinism, snapshot and replay tests assert this is false for the state.
static func has_unsupported(d: Variant) -> bool:
	return canonical(d).contains(UNSUPPORTED_PREFIX)


## SHA-256 hex digest of the canonical text of d.
static func of(d: Dictionary) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(canonical(d).to_utf8_buffer())
	return ctx.finish().hex_encode()


## The canonical text form (exposed for tests and debugging).
static func canonical(value: Variant) -> String:
	match typeof(value):
		TYPE_NIL:
			return "null"
		TYPE_BOOL:
			return "true" if value else "false"
		TYPE_INT:
			return str(value)
		TYPE_FLOAT:
			return "%.9f" % (float(value) + 0.0)  # + 0.0 turns -0.0 into 0.0
		TYPE_STRING, TYPE_STRING_NAME:
			return JSON.stringify(str(value))
		TYPE_VECTOR2:
			return canonical([value.x, value.y])
		TYPE_VECTOR2I:
			return canonical([value.x, value.y])
		TYPE_DICTIONARY:
			var entries: Array[String] = []
			for key: Variant in value.keys():
				entries.append(canonical(key) + ":" + canonical(value[key]))
			entries.sort()
			return "{" + ",".join(entries) + "}"
		TYPE_ARRAY, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, \
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_STRING_ARRAY:
			var parts: Array[String] = []
			for item: Variant in value:
				parts.append(canonical(item))
			return "[" + ",".join(parts) + "]"
		_:
			return UNSUPPORTED_PREFIX + str(typeof(value)) + ")"
