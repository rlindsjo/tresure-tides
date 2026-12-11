class_name SetFlagCommand
extends CosmeticCommand
## Selects an owned flag.


static func make(item_id: String, time: int) -> SetFlagCommand:
	var c := SetFlagCommand.new()
	c.item = item_id
	c.now = time
	return c


func type() -> String:
	return "set_flag"
