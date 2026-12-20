class_name AudioCue
extends RefCounted
## Names of the sounds the game can ask for. No assets are tied to them yet.

const CANNON: String = "cannon"
const HIT: String = "hit"
const DRENCH: String = "drench"
const BANK: String = "bank"
const CLAIM: String = "claim"
const MERCHANT_TRADE: String = "merchant_trade"
const SHIP_SELECT: String = "ship_select"
const SHIP_ORDER: String = "ship_order"
const LOOT_FISH: String = "loot_fish"
const LOOT_TREASURE: String = "loot_treasure"
const BOTTLE: String = "bottle"
const ARRR: String = "arrr"
const VICTORY_JINGLE: String = "victory_jingle"

## Every cue; also the order in which cues of one tick are played.
const ALL: Array[String] = [CANNON, HIT, DRENCH, BANK, CLAIM, MERCHANT_TRADE,
	SHIP_SELECT, SHIP_ORDER, LOOT_FISH, LOOT_TREASURE, BOTTLE, ARRR,
	VICTORY_JINGLE]
