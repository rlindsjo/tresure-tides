extends GutTest


func _of_kind(kind: String) -> Array[String]:
	var out: Array[String] = []
	for item: String in CosmeticData.ITEMS:
		if CosmeticData.kind_of(item) == kind:
			out.append(item)
	return out


func test_catalog_has_six_flags_six_sails_four_statues() -> void:
	assert_eq(_of_kind("flag").size(), 6)
	assert_eq(_of_kind("sail").size(), 6)
	assert_eq(_of_kind("statue").size(), 4)
	assert_eq(CosmeticData.ITEMS.size(), 16)


func test_defaults_are_free_and_others_priced_within_spec() -> void:
	assert_eq(CosmeticData.price("default_flag"), 0)
	assert_eq(CosmeticData.price("default_sail"), 0)
	for kind: String in ["flag", "sail"]:
		for item: String in _of_kind(kind):
			if not item.begins_with("default_"):
				var p: int = CosmeticData.price(item)
				assert_true(p >= 10 and p <= 40, "%s costs %d" % [item, p])
	var statue_prices: Array[int] = []
	for item: String in _of_kind("statue"):
		statue_prices.append(CosmeticData.price(item))
	statue_prices.sort()
	assert_eq(statue_prices, [60, 80, 100, 120])


func test_unknown_item_has_no_kind() -> void:
	assert_false(CosmeticData.exists("purple_flag"))
	assert_eq(CosmeticData.kind_of("purple_flag"), "")
	assert_false(CosmeticData.is_kind("purple_flag", "flag"))
	assert_true(CosmeticData.is_kind("red_flag", "flag"))
	assert_false(CosmeticData.is_kind("red_flag", "sail"))
