class_name MusicPlaylist
extends RefCounted
## Pure playlist order: which track plays next, wrapping around forever.


## Index after `current` in a list of `count` tracks; 0 when empty or past the end.
static func next_index(current: int, count: int) -> int:
	if count <= 0:
		return 0
	return (current + 1) % count
