class_name BuyCosmeticCommand
extends CosmeticCommand
## Buys a cosmetic item for gold.


static func make(item_id: String, time: int) -> BuyCosmeticCommand:
	var c := BuyCosmeticCommand.new()
	c.item = item_id
	c.now = time
	return c


func type() -> String:
	return "buy_cosmetic"
