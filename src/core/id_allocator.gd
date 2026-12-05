class_name IdAllocator
extends RefCounted
## Hands out increasing entity ids, starting at 1.

var _next_id: int = 1


## Returns a fresh id; never repeats.
func allocate() -> int:
	var id: int = _next_id
	_next_id += 1
	return id


func to_dict() -> Dictionary:
	return {"next_id": _next_id}


static func from_dict(d: Dictionary) -> IdAllocator:
	var allocator := IdAllocator.new()
	allocator._next_id = maxi(1, int(d.get("next_id", 1)))
	return allocator
