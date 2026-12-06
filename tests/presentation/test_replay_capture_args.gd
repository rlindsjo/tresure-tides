extends GutTest


func _parse(list: Array[String]) -> Dictionary:
	return ReplayCapture.parse_args(PackedStringArray(list))


func test_defaults_when_no_args() -> void:
	var out: Dictionary = _parse([])
	assert_eq(out["args"], {"replay": ReplayCapture.DEFAULT_REPLAY, "speed": 4, "start_tick": 0,
			"fog_style": "", "zoom": 1.0})


func test_valid_args_are_read() -> void:
	var out: Dictionary = _parse(["speed=5", "start_tick=600", "replay=res://a=b.json"])
	assert_eq(out["args"], {"replay": "res://a=b.json", "speed": 5, "start_tick": 600,
			"fog_style": "", "zoom": 1.0})


func test_unknown_key_and_malformed_args_are_rejected() -> void:
	for bad: String in ["foo=1", "junk", "speed", "=3"]:
		assert_true(_parse([bad]).has("error"), bad)


func test_speed_must_be_an_integer_from_1_to_8() -> void:
	for bad: String in ["0", "9", "-1", "2.5", "x", "", "99999999999999999999"]:
		assert_true(_parse(["speed=" + bad]).has("error"), "speed=" + bad)
	for good: String in ["1", "8"]:
		assert_true(_parse(["speed=" + good]).has("args"), "speed=" + good)


func test_start_tick_must_be_a_non_negative_integer() -> void:
	for bad: String in ["-1", "1.5", "abc", "", "99999999999999999999"]:
		assert_true(_parse(["start_tick=" + bad]).has("error"), "start_tick=" + bad)
	assert_true(_parse(["start_tick=0"]).has("args"))


func test_fog_style_arg_is_read() -> void:
	assert_eq(_parse(["fog_style=storm"])["args"]["fog_style"], "storm")


func test_unknown_fog_style_is_an_error() -> void:
	assert_true(_parse(["fog_style=pink"]).has("error"))


func test_zoom_arg_accepts_whole_and_decimal_numbers() -> void:
	assert_eq(_parse(["zoom=2"])["args"]["zoom"], 2.0)
	assert_eq(_parse(["zoom=0.5"])["args"]["zoom"], 0.5)


func test_zoom_outside_the_camera_range_or_not_a_number_is_an_error() -> void:
	for bad: String in ["zoom=0", "zoom=0.4", "zoom=2.5", "zoom=abc", "zoom="]:
		assert_true(_parse([bad]).has("error"), bad)


func test_empty_fog_style_is_an_error_and_case_is_ignored() -> void:
	assert_true(_parse(["fog_style="]).has("error"))
	assert_eq(_parse(["fog_style=STORM"])["args"]["fog_style"], "STORM")
