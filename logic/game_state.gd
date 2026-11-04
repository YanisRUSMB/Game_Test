extends RefCounted

const Defs = preload("res://shared/defs.gd")

var width := 48
var height := 32
var tiles := PackedByteArray()
var depth := 1
var player_pos := Vector2i.ZERO
var player := {}
var chests := {}          # Vector2i -> true
var enemies := {}         # id -> {"pos": Vector2i, "hp": int, "atk": int}
var next_enemy_id := 0
var stairs_pos := Vector2i.ZERO
var game_over := false


func _init() -> void:
	reset_player()


func reset_player() -> void:
	player = {"hp": 20, "max_hp": 20, "atk": 3, "def": 0, "xp": 0, "level": 1, "gold": 0}


func get_tile(p: Vector2i) -> int:
	if p.x < 0 or p.y < 0 or p.x >= width or p.y >= height:
		return Defs.WALL
	return tiles[p.y * width + p.x]


func set_tile(p: Vector2i, v: int) -> void:
	tiles[p.y * width + p.x] = v


func is_walkable(p: Vector2i) -> bool:
	return get_tile(p) == Defs.FLOOR


func enemy_at(p: Vector2i) -> int:
	for id in enemies:
		if enemies[id]["pos"] == p:
			return id
	return -1
