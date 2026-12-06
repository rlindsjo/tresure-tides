extends GutTest

var _panel: StartPanel
var _started: Array = []


func before_each() -> void:
	_panel = StartPanel.new()
	add_child_autofree(_panel)
	_started = []
	_panel.start_requested.connect(func(c: int, m: int, s: int) -> void: _started.append([c, m, s]))


func test_parse_seed_accepts_only_plain_digits_in_range() -> void:
	assert_eq(StartPanel.parse_seed("0"), 0)
	assert_eq(StartPanel.parse_seed("14"), 14)
	assert_eq(StartPanel.parse_seed(" 42 "), 42)
	assert_eq(StartPanel.parse_seed("999999"), 999999)
	for bad: String in ["", "  ", "-5", "+7", "1.5", "abc", "12a", "1000000",
			"99999999999999999999999", "1 2", "٣"]:
		assert_eq(StartPanel.parse_seed(bad), -1, "'%s' is rejected" % bad)


func test_start_with_a_bad_seed_shows_a_message_and_does_not_start() -> void:
	for bad: String in ["-5", "+7", "abc", "", "99999999999999999999999", "1000000"]:
		_panel.seed_edit.text = bad
		_panel.start_button.pressed.emit()
		assert_eq(_started.size(), 0, "'%s' does not start" % bad)
		assert_string_contains(_panel.message_label.text, "whole number")
		assert_eq(_panel.seed_edit.text, bad, "the field is left as typed")


func test_start_with_a_valid_seed_plays_exactly_the_shown_seed() -> void:
	_panel.seed_edit.text = " 0123 "
	_panel.start_button.pressed.emit()
	assert_eq(_started, [[4, 5, 123]])
	assert_eq(_panel.seed_edit.text, "123")
	assert_eq(_panel.message_label.text, "")


func test_random_button_gives_a_valid_seed() -> void:
	for i: int in 20:
		_panel.random_button.pressed.emit()
		assert_gte(StartPanel.parse_seed(_panel.seed_edit.text), 0)
