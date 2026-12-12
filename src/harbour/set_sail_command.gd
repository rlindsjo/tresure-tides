class_name SetSailCommand
extends CosmeticCommand
## Selects an owned sail colour.


static func make(item_id: String, time: int) -> SetSailCommand:
	var c := SetSailCommand.new()
	c.item = item_id
	c.now = time
	return c


func type() -> String:
	return "set_sail"
