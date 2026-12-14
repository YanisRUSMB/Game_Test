extends Node2D

const Defs = preload("res://shared/defs.gd")
const TILE := 16

var snap := {}
var cache = null


func render(snapshot: Dictionary) -> void:
	# print("[view] render")
	snap = snapshot
	queue_redraw()


func _draw() -> void:
	if snap.is_empty():
		return
	var w: int = snap["width"]
	var tiles: PackedByteArray = snap["tiles"]
	for i in tiles.size():
		var c := Color("22222a") if tiles[i] == Defs.WALL else Color("6b6b60")
		draw_rect(Rect2(Vector2(i % w, i / w) * TILE, Vector2(TILE, TILE)), c)
	_cell(snap["stairs"], Color("f5d742"))
	for p in snap["chests"]:
		_cell(p, Color("e08a2e"), 3)
	for p in snap["enemies"]:
		_cell(p, Color("e04848"), 2)
	_cell(snap["player_pos"], Color("8a8a8a") if snap["game_over"] else Color("4fc3f7"), 1)


func _cell(p: Vector2i, c: Color, inset: int = 0) -> void:
	draw_rect(Rect2(Vector2(p) * TILE + Vector2(inset, inset), Vector2(TILE - 2 * inset, TILE - 2 * inset)), c)

func on_texture_ready(_role: String) -> void:
	queue_redraw()
