class_name BeachScan
extends RefCounted
## The beach tiles of a map and the sea cell each one is worked from.
##
## A beach tile is a SAND tile of an island in `map.islands` (home islands are
## not in that list) with an orthogonal neighbour in the `open` set (open sea:
## reachable from home dock 0 and outside home waters). Its landing cell is
## the first such neighbour in the order N, E, S, W. `tiles` and `landings`
## are parallel, in island then tile order.

const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var tiles: Array[Vector2i] = []
var landings: Array[Vector2i] = []


## `open` is a Dictionary whose keys are the open sea cells.
static func scan(map: SeaMap, open: Dictionary) -> BeachScan:
	var out := BeachScan.new()
	for isl: IslandSite in map.islands:
		for t: Vector2i in isl.tiles:
			if map.get_kind(t) != TileKind.Kind.SAND:
				continue
			for d: Vector2i in SIDES:
				if open.has(t + d):
					out.tiles.append(t)
					out.landings.append(t + d)
					break
	return out
