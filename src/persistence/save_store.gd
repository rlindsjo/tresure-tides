class_name SaveStore
extends RefCounted
## File IO for the save (no scene tree, no clock). The folder is a constructor
## argument so tests use a temp dir. Files: save.json, save.json.bak,
## save.json.tmp, save.corrupt.json (and save.corrupt.N.json for later ones).

const FILE: String = "save.json"
const BAK: String = "save.json.bak"
const TMP: String = "save.json.tmp"
const CORRUPT_COPY: String = "save.corrupt.json"

var dir: String
var read_only: bool = false
## True after load() found save.json unusable: its text is already kept as a
## corrupt copy, so save() deletes it instead of replacing a good .bak with it.
var _main_bad: bool = false


func _init(folder: String) -> void:
	dir = folder


func _path(file_name: String) -> String:
	return dir.path_join(file_name)


## Tries save.json, then (if save.json is missing) a complete save.json.tmp, then
## save.json.bak, else a new game (created_at = now). Bad files are copied to
## save.corrupt*.json, never deleted. A save from a newer game (in save.json or
## the backup) gives error too_new, a new game in memory and read_only (save()
## then refuses). The result's data is always a usable save; ok is false only
## when a file was unusable and no backup helped.
func load(now: int = 0) -> SaveResult:
	read_only = false
	_main_bad = false
	var main_error: String = ""
	if FileAccess.file_exists(_path(FILE)):
		var r: SaveResult = SaveCodec.decode(_read(FILE))
		if r.ok:
			return r
		if r.error == SaveResult.TOO_NEW:
			read_only = true
			return _fresh(now, false, SaveResult.TOO_NEW)
		_keep_corrupt(FILE)
		_main_bad = true
		main_error = r.error
	else:
		var t: SaveResult = _try_file(TMP)
		if t != null and t.ok:
			return t
	var b: SaveResult = _try_file(BAK)
	if b != null:
		if b.ok:
			return b
		if b.error == SaveResult.TOO_NEW:
			read_only = true
			return _fresh(now, false, SaveResult.TOO_NEW)
		if main_error == "":
			main_error = b.error
	return _fresh(now, main_error == "", main_error)


## Writes tmp, moves the old file to .bak, renames tmp to the save. Returns "ok" or
## an error string ("read_only", "invalid", "write"). Never touches a save from a
## newer game, even from a store that did not call load().
func save(data: Dictionary) -> String:
	if read_only or _on_disk_is_newer():
		return SaveResult.READ_ONLY
	var text: String = SaveCodec.encode(data)
	if not SaveCodec.decode(text).ok:
		return SaveResult.INVALID
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return "write"
	var f := FileAccess.open(_path(TMP), FileAccess.WRITE)
	if f == null:
		return "write"
	f.store_string(text)
	var write_error: int = f.get_error()
	f.close()
	if write_error != OK or _read(TMP) != text:
		return "write"
	var d := DirAccess.open(dir)
	if d == null:
		return "write"
	if d.file_exists(FILE):
		if _main_bad:
			if d.remove(FILE) != OK:
				return "write"
		else:
			if d.file_exists(BAK) and d.remove(BAK) != OK:
				return "write"
			if d.rename(FILE, BAK) != OK:
				return "write"
	if d.rename(TMP, FILE) != OK:
		return "write"
	_main_bad = false
	return "ok"


func _read(file_name: String) -> String:
	var f := FileAccess.open(_path(file_name), FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()


func _on_disk_is_newer() -> bool:
	for file_name: String in [FILE, BAK]:
		if FileAccess.file_exists(_path(file_name)):
			if SaveCodec.decode(_read(file_name)).error == SaveResult.TOO_NEW:
				return true
	return false


## The file's decode result, or null when it does not exist. A corrupt or
## invalid backup is kept as a corrupt copy.
func _try_file(file_name: String) -> SaveResult:
	if not FileAccess.file_exists(_path(file_name)):
		return null
	var r: SaveResult = SaveCodec.decode(_read(file_name))
	if not r.ok and r.error != SaveResult.TOO_NEW and file_name == BAK:
		_keep_corrupt(file_name)
	return r


## Copies a bad file to the first free save.corrupt[.N].json; never overwrites.
func _keep_corrupt(file_name: String) -> void:
	var target: String = CORRUPT_COPY
	var n: int = 1
	while FileAccess.file_exists(_path(target)):
		target = "save.corrupt.%d.json" % n
		n += 1
	var o := FileAccess.open(_path(target), FileAccess.WRITE)
	if o != null:
		o.store_string(_read(file_name))


func _fresh(now: int, ok: bool, err: String) -> SaveResult:
	var r := SaveResult.success(SaveCodec.new_save(now))
	r.ok = ok
	r.error = err
	r.read_only = read_only
	return r
