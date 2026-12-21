class_name MapFixtures
extends RefCounted
## Builds small SeaMaps from text rows for tests.
## '.' sea, '#' sand, 'g' grass, 'r' rock.
## Returns null (no error output) for an unknown character or uneven rows.


static func from_rows(rows: Array[String]) -> SeaMap:
	if rows.is_empty():
		return null
	var m := SeaMap.create(rows[0].length(), rows.size())
	for y: int in rows.size():
		if rows[y].length() != m.width:
			return null
		for x: int in m.width:
			var kind: int
			match rows[y][x]:
				".":
					kind = TileKind.Kind.SEA
				"#":
					kind = TileKind.Kind.SAND
				"g":
					kind = TileKind.Kind.GRASS
				"r":
					kind = TileKind.Kind.ROCK
				_:
					return null
			m.set_kind(Vector2i(x, y), kind)
	return m


## Rows with every land tile in one non-harbour island (id 1), and the given
## home docks (none by default, so no home waters).
static func with_island(rows: Array[String], docks: Array[Vector2i] = []) -> SeaMap:
	var m: SeaMap = from_rows(rows)
	var isl := IslandSite.new()
	isl.id = 1
	for y: int in m.height:
		for x: int in m.width:
			if not m.is_sailable(Vector2i(x, y)):
				isl.tiles.append(Vector2i(x, y))
	m.islands.append(isl)
	m.home_docks = docks
	return m


## A 24x16 map with one island, land at x 8..13, y 5..8: a sand ring around a
## grass core (x 9..12, y 6..7). Open sea is y <= 3, y >= 10, x <= 6 and x >= 15.
static func ring_island(docks: Array[Vector2i] = []) -> SeaMap:
	var rows: Array[String] = []
	for y: int in 16:
		var row: String = ".".repeat(24)
		if y == 5 or y == 8:
			row = ".".repeat(8) + "######" + ".".repeat(10)
		elif y == 6 or y == 7:
			row = ".".repeat(8) + "#gggg#" + ".".repeat(10)
		rows.append(row)
	return with_island(rows, docks)
