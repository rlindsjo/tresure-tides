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
