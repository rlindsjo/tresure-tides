extends GutTest

const SLOOP: int = ShipClass.Kind.SLOOP

var _v: Voyage
var _sel: ShipSelection
var _me: int
var _rival: int


func before_each() -> void:
	_v = SimHelpers.voyage(SimHelpers.empty_sea(20, 5),
		[Vector2i(1, 2), Vector2i(18, 2)] as Array[Vector2i], [SLOOP, SLOOP] as Array[int])
	_me = _v.get_state().captain_for_slot(0).id
	_rival = _v.get_state().captain_for_slot(1).id
	_sel = ShipSelection.new()
	_sel.start(_v.get_state(), _me)


func test_starts_on_the_players_first_ship() -> void:
	assert_eq(_sel.selected_id, _v.get_state().first_ship_of(_me).id)


func test_selects_another_own_ship_and_emits_changed() -> void:
	var other: Ship = SimHelpers.add_ship(_v, _me, Vector2i(4, 2))
	watch_signals(_sel)
	assert_true(_sel.select(_v.get_state(), other.id))
	assert_eq(_sel.selected_id, other.id)
	assert_signal_emit_count(_sel, "changed", 1)


func test_reselecting_the_same_ship_is_true_without_a_signal() -> void:
	watch_signals(_sel)
	assert_true(_sel.select(_v.get_state(), _sel.selected_id))
	assert_signal_not_emitted(_sel, "changed")


func test_a_rival_ship_is_refused() -> void:
	var before: int = _sel.selected_id
	watch_signals(_sel)
	assert_false(_sel.select(_v.get_state(), _v.get_state().first_ship_of(_rival).id))
	assert_eq(_sel.selected_id, before)
	assert_signal_not_emitted(_sel, "changed")


func test_an_unknown_ship_is_refused() -> void:
	assert_false(_sel.select(_v.get_state(), 9999))


func test_validate_keeps_a_valid_selection() -> void:
	var other: Ship = SimHelpers.add_ship(_v, _me, Vector2i(4, 2))
	_sel.select(_v.get_state(), other.id)
	watch_signals(_sel)
	_sel.validate(_v.get_state())
	assert_eq(_sel.selected_id, other.id)
	assert_signal_not_emitted(_sel, "changed")


func test_validate_falls_back_to_the_lowest_own_ship_when_the_selection_is_gone() -> void:
	var first_id: int = _sel.selected_id
	var other: Ship = SimHelpers.add_ship(_v, _me, Vector2i(4, 2))
	_sel.select(_v.get_state(), other.id)
	_v.get_state().ships.erase(other)
	watch_signals(_sel)
	_sel.validate(_v.get_state())
	assert_eq(_sel.selected_id, first_id)
	assert_signal_emit_count(_sel, "changed", 1)
