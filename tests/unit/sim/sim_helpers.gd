class_name SimHelpers
extends RefCounted
## Builders shared by sim tests.


## Voyage on a map built from rows; docks are the home docks (slot order).
static func voyage(rows: Array[String], docks: Array[Vector2i], classes: Array[int],
		seconds: float = 60.0, seed_value: int = 1) -> Voyage:
	var m: SeaMap = MapFixtures.from_rows(rows)
	m.home_docks = docks
	return Voyage.create(m, seed_value, seconds, classes)


static func sail(captain_id: int, tick: int, target: Vector2i) -> SailToCommand:
	var c := SailToCommand.new()
	c.captain_id = captain_id
	c.tick = tick
	c.target = target
	return c


static func empty_sea(w: int, h: int) -> Array[String]:
	var rows: Array[String] = []
	for y: int in h:
		rows.append(".".repeat(w))
	return rows


static func step_n(v: Voyage, n: int) -> void:
	for i: int in n:
		v.step()
