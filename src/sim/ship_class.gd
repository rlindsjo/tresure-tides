class_name ShipClass
extends RefCounted
## Ship classes and their stats (design.md "Ships", spec "Ship classes").
## Cannons are stored but unused until M3.

enum Kind { SLOOP, BRIGANTINE, GALLEON }


static func is_valid(kind: int) -> bool:
	return kind >= Kind.SLOOP and kind <= Kind.GALLEON


## Tiles per second.
static func speed(kind: int) -> float:
	match kind:
		Kind.BRIGANTINE:
			return 2.8
		Kind.GALLEON:
			return 2.2
	return 3.5


static func cargo_slots(kind: int) -> int:
	match kind:
		Kind.BRIGANTINE:
			return 6
		Kind.GALLEON:
			return 10
	return 3


## Radians per second.
static func turn_rate(kind: int) -> float:
	match kind:
		Kind.BRIGANTINE:
			return 2.5
		Kind.GALLEON:
			return 1.5
	return 4.0


## Cannons fire one ball each per volley (spec M3 T3).
static func cannons(kind: int) -> int:
	match kind:
		Kind.BRIGANTINE:
			return 2
		Kind.GALLEON:
			return 3
	return 1


## Ticks between volleys.
static func reload_ticks(kind: int) -> int:
	match kind:
		Kind.BRIGANTINE:
			return 50
		Kind.GALLEON:
			return 60
	return 40


## Sideways distance between neighbouring balls of one volley, in tiles.
static func ball_spread(kind: int) -> float:
	match kind:
		Kind.BRIGANTINE:
			return SimConstants.BALL_SPREAD_BRIGANTINE
		Kind.GALLEON:
			return SimConstants.BALL_SPREAD_GALLEON
	return 0.0
