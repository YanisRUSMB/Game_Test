extends RefCounted

const Defs = preload("res://shared/defs.gd")


static func can_move(snap: Dictionary, from: Vector2i, dir: Vector2i) -> bool:
	var target := from + dir
	var tiles: PackedByteArray = snap["tiles"]
	var width: int = snap["width"]
	var height := tiles.size() / width
	if target.x < 0 or target.y < 0 or target.x >= width or target.y >= height:
		return false
	if tiles[target.y * width + target.x] == Defs.WALL:
		return false
	if target in snap["enemies"]:
		return false
	return true
