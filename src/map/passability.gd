class_name Passability
extends RefCounted
## The one rule for "can a ship be on this cell". NavGrid, MapFairness, ship
## purchase, order picking and merchants all ask here, so a later change (the
## shore buffer of M2d) touches only this function.


## True for in-bounds sailable cells.
static func is_open(map: SeaMap, cell: Vector2i) -> bool:
	return map.is_sailable(cell)
