class_name MerchantCargoLayout
extends RefCounted
## Compact cargo summary for a merchant ship: up to MAX_ICONS icons of the most
## numerous kinds plus a count label such as "x12". Pure; used by MerchantLayer.

const MAX_ICONS: int = 3


## Icon kinds to draw (most numerous first, ties by first appearance) and the
## count text. Empty cargo gives no icons and an empty text.
static func layout(cargo: Array) -> Dictionary:
	if cargo.is_empty():
		return {"icons": [] as Array[String], "text": ""}
	var counts: Dictionary = {}
	var order: Array[String] = []
	for kind: String in cargo:
		if not counts.has(kind):
			counts[kind] = 0
			order.append(kind)
		counts[kind] = int(counts[kind]) + 1
	var ranked: Array[String] = []
	while not order.is_empty() and ranked.size() < MAX_ICONS:
		var best: String = order[0]
		for kind: String in order:
			if int(counts[kind]) > int(counts[best]):
				best = kind
		ranked.append(best)
		order.erase(best)
	return {"icons": ranked, "text": "x%d" % cargo.size()}
