extends GutTest


func test_args_parse_key_value_pairs_and_ignore_the_rest() -> void:
	var args: Dictionary = ReplayCapture.parse_args(
			PackedStringArray(["speed=5", "replay=res://a=b.json", "junk"]))
	assert_eq(args, {"speed": "5", "replay": "res://a=b.json"})
