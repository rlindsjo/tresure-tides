class_name HarbourSession
extends RefCounted
## The loaded save while the game runs: the live HarbourState plus the file it
## came from. `save()` writes the state back and leaves the profile as loaded.

var state: HarbourState

var _store: SaveStore
var _data: Dictionary


## Loads the save in `folder` (a new game if there is none). `now` is whole Unix
## seconds.
static func open(folder: String, now: int) -> HarbourSession:
	var session := HarbourSession.new()
	session._store = SaveStore.new(folder)
	var result: SaveResult = session._store.load(now)
	if not result.ok:
		push_warning("Save could not be loaded (%s); starting from a new game." % result.error)
	session._data = result.data
	session.state = HarbourState.from_dict(session._data["harbour"])
	return session


## Returns SaveStore.save's answer: "ok" or an error string.
func save() -> String:
	_data["harbour"] = state.to_dict()
	var outcome: String = _store.save(_data)
	if outcome != "ok":
		push_warning("Save failed: %s" % outcome)
	return outcome
