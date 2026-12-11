extends GutTest
## Serialisation of the cosmetic commands (CosmeticCommand and subclasses).


func _commands() -> Array[HarbourCommand]:
	return [
		BuyCosmeticCommand.make("red_flag", 11),
		SetFlagCommand.make("red_flag", 12),
		SetSailCommand.make("blue_sail", 13),
		PlaceStatueCommand.make("anchor_statue", 7, 14),
	]


func test_cosmetic_commands_round_trip_through_json() -> void:
	var types: Array[String] = []
	for c: HarbourCommand in _commands():
		var d: Dictionary = c.to_dict()
		types.append(str(d["type"]))
		var back: HarbourCommand = HarbourCommand.from_dict(JSON.parse_string(JSON.stringify(d)))
		assert_not_null(back, str(d))
		assert_eq(back.get_script(), c.get_script(), str(d))
		assert_eq(back.to_dict(), d)
	assert_eq(types, ["buy_cosmetic", "set_flag", "set_sail", "place_statue"])


func test_place_statue_dict_fields() -> void:
	assert_eq(PlaceStatueCommand.make("anchor_statue", 8, 5).to_dict(),
		{"type": "place_statue", "now": 5, "item": "anchor_statue", "plot": 8})


func test_from_dict_rejects_malformed_cosmetic_commands() -> void:
	for c: HarbourCommand in _commands():
		var good: Dictionary = c.to_dict()
		for key: String in good:
			var d: Dictionary = good.duplicate()
			d.erase(key)
			assert_null(HarbourCommand.from_dict(d), "missing %s in %s" % [key, good])
		assert_null(HarbourCommand.from_dict(good.merged({"item": 5}, true)), str(good))
		assert_null(HarbourCommand.from_dict(good.merged({"now": -1}, true)), str(good))
	var place: Dictionary = PlaceStatueCommand.make("anchor_statue", 7, 1).to_dict()
	assert_null(HarbourCommand.from_dict(place.merged({"plot": 7.5}, true)))
	assert_null(HarbourCommand.from_dict(place.merged({"plot": "7"}, true)))
