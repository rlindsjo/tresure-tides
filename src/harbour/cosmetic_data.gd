class_name CosmeticData
extends RefCounted
## Const catalog of harbour cosmetics (docs/specs/m5.md "Cosmetics"): 6 flags,
## 6 sail colours and 4 statues, each with a gold price [start]. The default
## flag and sail are free and owned by every new game. Cosmetics never affect
## balance.

const FLAG: String = "flag"
const SAIL: String = "sail"
const STATUE: String = "statue"

const DEFAULT_FLAG: String = "default_flag"
const DEFAULT_SAIL: String = "default_sail"

## Item id -> [kind, gold price].
const ITEMS: Dictionary = {
	DEFAULT_FLAG: [FLAG, 0],
	"red_flag": [FLAG, 10],
	"blue_flag": [FLAG, 15],
	"green_flag": [FLAG, 20],
	"black_flag": [FLAG, 30],
	"gold_flag": [FLAG, 40],
	DEFAULT_SAIL: [SAIL, 0],
	"red_sail": [SAIL, 10],
	"blue_sail": [SAIL, 15],
	"green_sail": [SAIL, 20],
	"black_sail": [SAIL, 30],
	"gold_sail": [SAIL, 40],
	"anchor_statue": [STATUE, 60],
	"mermaid_statue": [STATUE, 80],
	"kraken_statue": [STATUE, 100],
	"captain_statue": [STATUE, 120],
}


static func exists(item: String) -> bool:
	return ITEMS.has(item)


## The item's kind (FLAG, SAIL or STATUE), or "" for an unknown item.
static func kind_of(item: String) -> String:
	if not ITEMS.has(item):
		return ""
	return str(ITEMS[item][0])


## Gold price of a known item.
static func price(item: String) -> int:
	return int(ITEMS[item][1])


## True if `item` exists and is of `kind`.
static func is_kind(item: String, kind: String) -> bool:
	return kind_of(item) == kind
