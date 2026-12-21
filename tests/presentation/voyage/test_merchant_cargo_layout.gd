extends GutTest


func test_empty_cargo_shows_nothing() -> void:
	var out: Dictionary = MerchantCargoLayout.layout([])
	assert_eq((out["icons"] as Array).size(), 0)
	assert_eq(out["text"], "")


func test_count_text_is_total_items() -> void:
	var cargo: Array = ["wood", "wood", "rum", "rum", "rum", "gold", "wood", "rum"]
	assert_eq(MerchantCargoLayout.layout(cargo)["text"], "x8")


func test_icons_are_most_numerous_kinds_first() -> void:
	var cargo: Array = ["wood", "rum", "rum", "rum", "gold", "gold"]
	assert_eq(MerchantCargoLayout.layout(cargo)["icons"], ["rum", "gold", "wood"])


func test_tied_kinds_keep_their_first_appearance_order() -> void:
	var cargo: Array = ["x", "y", "y", "x", "z"]
	assert_eq(MerchantCargoLayout.layout(cargo)["icons"], ["x", "y", "z"])


func test_icons_capped_at_max() -> void:
	var cargo: Array = ["a", "b", "c", "d", "e", "e"]
	var icons: Array = MerchantCargoLayout.layout(cargo)["icons"]
	assert_eq(icons.size(), MerchantCargoLayout.MAX_ICONS)
	assert_eq(icons[0], "e")


func test_count_drops_after_a_hit_removes_cargo() -> void:
	var cargo: Array = ["wood", "wood", "rum", "rum"]
	cargo.resize(cargo.size() - 2)
	assert_eq(MerchantCargoLayout.layout(cargo)["text"], "x2")
