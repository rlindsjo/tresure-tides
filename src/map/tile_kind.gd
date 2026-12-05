class_name TileKind
extends RefCounted
## Kinds of map tile. Stored as ints in SeaMap.tiles and in dictionaries.
## Only SEA is sailable.

enum Kind { SEA, SAND, GRASS, ROCK }


static func is_sailable(kind: int) -> bool:
	return kind == Kind.SEA
