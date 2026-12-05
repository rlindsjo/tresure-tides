class_name MapFixtures
extends RefCounted
## Builds small SeaMaps from text rows for tests.
## '.' sea, '#' sand, 'g' grass, 'r' rock.


static func from_rows(rows: Array[String]) -> SeaMap:
	var m := SeaMap.create(rows[0].length(), rows.size())
	for y: int in rows.size():
		for x: int in rows[y].length():
			match rows[y][x]:
				"#":
					m.set_kind(Vector2i(x, y), TileKind.Kind.SAND)
				"g":
					m.set_kind(Vector2i(x, y), TileKind.Kind.GRASS)
				"r":
					m.set_kind(Vector2i(x, y), TileKind.Kind.ROCK)
	return m
