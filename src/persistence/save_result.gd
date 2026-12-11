class_name SaveResult
extends RefCounted
## Outcome of decoding or loading a save. `data` is the save dictionary
## (null on a failed decode; `SaveStore.load` always returns a usable save).

const CORRUPT: String = "corrupt"
const TOO_NEW: String = "too_new"
const INVALID: String = "invalid"
const READ_ONLY: String = "read_only"

var ok: bool = false
var data: Variant = null
## Empty when ok, else one of the constants above.
var error: String = ""
## Set by SaveStore.load when a newer file must never be overwritten.
var read_only: bool = false


static func success(d: Dictionary) -> SaveResult:
	var r := SaveResult.new()
	r.ok = true
	r.data = d
	return r


static func failure(err: String) -> SaveResult:
	var r := SaveResult.new()
	r.error = err
	return r
