extends GutTest
## LootVisibility: what the player sees of crates, wrecks, claims, docks, treasure.

const SLOOP: int = ShipClass.Kind.SLOOP

var _state: VoyageState
var _player: Captain


func before_each() -> void:
	# 30x3 open sea, two captains: slot 0 at x=1, slot 1 at x=28.
	var v: Voyage = SimHelpers.voyage(SimHelpers.empty_sea(30, 3),
		[Vector2i(1, 1), Vector2i(28, 1)] as Array[Vector2i], [SLOOP, SLOOP] as Array[int])
	_state = v.get_state()
	_state.crates.clear()
	_state.wrecks.clear()
	_state.treasure.clear()
	_state.claims.clear()
	_player = _state.captain_for_slot(0)


func _reveal(cell: Vector2i) -> void:
	_player.fog[cell.y * _state.map.width + cell.x] = 1


func _crate(id: int, tile: Vector2i, respawn_at: int = -1) -> Crate:
	var c := Crate.new()
	c.id = id
	c.tile = tile
	c.respawn_at = respawn_at
	_state.crates.append(c)
	return c


func _kinds(items: Array[Dictionary]) -> Array:
	return items.map(func(i: Dictionary) -> String: return LootVisibility.key_of(i))


func _island(id: int, dock: Vector2i, owner_id: int = -1) -> void:
	var site: IslandSite = SimHelpers.harbour(id, dock + Vector2i(0, 1), dock)
	_state.map.islands.append(site)
	var claim := IslandClaim.new()
	claim.island_id = id
	claim.owner = owner_id
	_state.claims.append(claim)


func _spot(id: int, tile: Vector2i, dug: bool = false, known: bool = true) -> void:
	var t := TreasureSpot.new()
	t.id = id
	t.tile = tile
	t.access = tile
	t.dug = dug
	_state.treasure.append(t)
	if known:
		_player.known_treasure.append(id)


func _items() -> Array[Dictionary]:
	return LootVisibility.items_for(_state, _player.id)


func test_present_revealed_crate_is_shown() -> void:
	_reveal(Vector2i(5, 1))
	_crate(1, Vector2i(5, 1))
	assert_eq(_kinds(_items()).has("crate:1"), true)


func test_unrevealed_crate_is_hidden() -> void:
	_crate(1, Vector2i(20, 1))
	assert_false(_kinds(_items()).has("crate:1"))


func test_collected_crate_is_hidden_until_it_respawns() -> void:
	_reveal(Vector2i(5, 1))
	_crate(1, Vector2i(5, 1), 400)
	assert_false(_kinds(_items()).has("crate:1"))


func test_wreck_shown_while_it_has_loot_and_hidden_once_emptied() -> void:
	_reveal(Vector2i(6, 1))
	var w: Wreck = Wreck.from_site(SimHelpers.wreck_site(3, Vector2i(6, 1), ["wood"] as Array[String]))
	_state.wrecks.append(w)
	assert_true(_kinds(_items()).has("wreck:3"))
	w.cargo.clear()
	assert_false(_kinds(_items()).has("wreck:3"))


func test_unrevealed_wreck_is_hidden() -> void:
	_state.wrecks.append(Wreck.from_site(SimHelpers.wreck_site(3, Vector2i(25, 1), ["wood"] as Array[String])))
	assert_false(_kinds(_items()).has("wreck:3"))


func test_claim_on_revealed_island_shows_current_owner_slot() -> void:
	_reveal(Vector2i(8, 2))
	_island(7, Vector2i(8, 1))
	assert_eq(_items().filter(func(i: Dictionary) -> bool: return i["kind"] == "claim")[0]["owner_slot"], -1)
	_state.claims[0].owner = _state.captain_for_slot(1).id
	assert_eq(_items().filter(func(i: Dictionary) -> bool: return i["kind"] == "claim")[0]["owner_slot"], 1)


func test_claim_on_unrevealed_island_is_hidden_even_if_owned() -> void:
	_island(7, Vector2i(20, 1), _state.captain_for_slot(1).id)
	assert_false(_kinds(_items()).has("claim:7"))


func test_known_undug_treasure_shows_under_fog() -> void:
	_spot(4, Vector2i(25, 1))
	assert_false(Visibility.is_revealed(_state, _player.id, Vector2i(25, 1)))
	assert_true(_kinds(_items()).has("treasure:4"))


func test_unknown_treasure_is_never_shown_even_when_revealed() -> void:
	_reveal(Vector2i(9, 1))
	_spot(4, Vector2i(9, 1), false, false)
	assert_false(_kinds(_items()).has("treasure:4"))


func test_dug_treasure_is_never_shown() -> void:
	_spot(4, Vector2i(9, 1), true)
	assert_false(_kinds(_items()).has("treasure:4"))


func test_treasure_draws_above_the_fog() -> void:
	assert_gt(ViewConstants.Z_KNOWN_TREASURE, ViewConstants.Z_FOG)


func test_own_home_dock_is_shown_and_unexplored_rival_dock_is_not() -> void:
	var docks: Array = _items().filter(func(i: Dictionary) -> bool: return i["kind"] == "home_dock")
	assert_eq(docks.size(), 1)
	assert_eq(docks[0]["owner_slot"], 0)
	assert_eq(docks[0]["cell"], Vector2i(1, 1))


func test_explored_rival_dock_is_shown_with_its_slot() -> void:
	_reveal(Vector2i(28, 1))
	var docks: Array = _items().filter(func(i: Dictionary) -> bool: return i["kind"] == "home_dock")
	assert_eq(docks.map(func(i: Dictionary) -> int: return i["owner_slot"]), [0, 1])


func test_items_are_sorted_by_kind_then_id() -> void:
	for x in [3, 4, 5]:
		_reveal(Vector2i(x, 1))
	_crate(9, Vector2i(3, 1))
	_crate(2, Vector2i(4, 1))
	_spot(1, Vector2i(25, 1))
	_state.wrecks.append(Wreck.from_site(SimHelpers.wreck_site(5, Vector2i(5, 1), ["fish"] as Array[String])))
	assert_eq(_kinds(_items()), ["crate:2", "crate:9", "wreck:5", "home_dock:%d" % _player.id, "treasure:1"])


func test_unknown_viewer_sees_nothing() -> void:
	assert_eq(LootVisibility.items_for(_state, -5).size(), 0)


func _claims() -> Array:
	return _items().filter(func(i: Dictionary) -> bool: return i["kind"] == "claim")


func test_claim_shows_when_only_its_flag_cell_is_revealed() -> void:
	_island(7, Vector2i(20, 1))  # island tile (and flag cell) is (20, 2)
	_reveal(Vector2i(20, 2))
	assert_eq(_claims().size(), 1)
	assert_eq(_claims()[0]["cell"], Vector2i(20, 2))


func test_claim_hidden_when_only_the_dock_or_another_island_tile_is_revealed() -> void:
	_island(7, Vector2i(20, 1))
	_state.map.islands[0].tiles.append(Vector2i(22, 2))
	_reveal(Vector2i(20, 1))
	_reveal(Vector2i(22, 2))
	assert_eq(_claims().size(), 0)


func test_flag_cell_tie_goes_to_lower_y_then_lower_x() -> void:
	# Dock (10, 1); (9, 2) and (11, 2) tie: lower x wins. Adding (11, 0), also
	# at the same distance, the lower y wins.
	var site := IslandSite.new()
	site.id = 7
	site.harbour = true
	site.dock = Vector2i(10, 1)
	site.tiles = [Vector2i(11, 2), Vector2i(9, 2)] as Array[Vector2i]
	_state.map.islands.append(site)
	var claim := IslandClaim.new()
	claim.island_id = 7
	_state.claims.append(claim)
	_reveal(Vector2i(9, 2))
	_reveal(Vector2i(11, 2))
	assert_eq(_claims()[0]["cell"], Vector2i(9, 2))
	site.tiles.append(Vector2i(11, 0))
	_reveal(Vector2i(11, 0))
	assert_eq(_claims()[0]["cell"], Vector2i(11, 0))
