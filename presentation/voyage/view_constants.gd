class_name ViewConstants
extends RefCounted
## Shared numbers for the voyage view: units, captain colours, draw order.

## World pixels per tile. Sim positions are tile units; world pixel = tile x TILE_PX.
const TILE_PX: int = 64

## Captain colours by slot: red, blue, green, yellow (the Kenney sail colours).
const SLOT_COLORS: Array[Color] = [
	Color("d9534f"),
	Color("4f7fc0"),
	Color("5aa83c"),
	Color("e3b01c"),
]

## Off-switch for the decorative ambience (cloud shadows, gulls, shimmer).
const AMBIENCE_ENABLED: bool = true

## Draw order (z_index) of the voyage layers, back to front.
const Z_TERRAIN: int = 0
const Z_LOOT: int = 10
const Z_ROUTE: int = 15
const Z_SHIPS: int = 20
const Z_FOG: int = 30
## The player's known treasure X shows through the fog: above it.
const Z_KNOWN_TREASURE: int = 35
## Ship captions ("Ahoy!"): above the fog and what shows through it.
const Z_CAPTIONS: int = 40

## Ship sprites point bow-down (the pointed hull end at the bottom of the png).
## Sim heading 0 is +x and grows clockwise on screen (+y is down), so a bow-down
## sprite at rotation 0 has heading PI / 2. Use:
##     sprite.rotation = heading + SHIP_ROTATION_OFFSET   (offset is -PI / 2)
const SHIP_ROTATION_OFFSET: float = -PI / 2.0

## Ship length on screen in tiles; the source png is SHIP_SOURCE_HEIGHT px long.
const SHIP_LENGTH_TILES: float = 1.2
const SHIP_SOURCE_HEIGHT: float = 113.0
## Uniform scale to apply to a ship sprite.
const SHIP_SCALE: float = SHIP_LENGTH_TILES * float(TILE_PX) / SHIP_SOURCE_HEIGHT


## Colour for a captain slot; out-of-range slots wrap.
static func slot_color(slot: int) -> Color:
	return SLOT_COLORS[posmod(slot, SLOT_COLORS.size())]
