extends GutTest


func _cmd(kind: String, id: int) -> WorkSiteCommand:
	var c := WorkSiteCommand.new()
	c.captain_id = 2
	c.ship_id = 9
	c.tick = 44
	c.site_kind = kind
	c.site_id = id
	return c


func test_work_site_command_round_trips() -> void:
	for kind: String in WorkSiteCommand.KINDS:
		var c: WorkSiteCommand = _cmd(kind, 7)
		var d: Dictionary = c.to_dict()
		assert_eq(d["type"], "work_site")
		var back: Command = Command.from_dict(JSON.parse_string(JSON.stringify(d)))
		assert_true(back is WorkSiteCommand)
		var w: WorkSiteCommand = back
		assert_eq([w.captain_id, w.ship_id, w.tick, w.site_kind, w.site_id], [2, 9, 44, kind, 7])
		assert_eq(w.to_dict(), d)


func test_work_site_command_from_dict_rejects_bad_kind_or_id() -> void:
	var good: Dictionary = _cmd("wreck", 3).to_dict()
	assert_not_null(Command.from_dict(good))
	var bad: Dictionary = good.duplicate()
	bad["site_kind"] = "fish"
	assert_null(Command.from_dict(bad), "unknown kind")
	bad = good.duplicate()
	bad["site_kind"] = 4
	assert_null(Command.from_dict(bad), "kind is not a string")
	bad = good.duplicate()
	bad.erase("site_kind")
	assert_null(Command.from_dict(bad), "missing kind")
	bad = good.duplicate()
	bad.erase("site_id")
	assert_null(Command.from_dict(bad), "missing id")
	for value: Variant in ["3", 3.5, null, [3]]:
		bad = good.duplicate()
		bad["site_id"] = value
		assert_null(Command.from_dict(bad), "id %s" % [value])
	bad = good.duplicate()
	bad["site_id"] = 3.0
	assert_not_null(Command.from_dict(bad), "JSON numbers are floats")
	bad = good.duplicate()
	bad.erase("ship_id")
	assert_null(Command.from_dict(bad), "ship id is required as for every ship command")
