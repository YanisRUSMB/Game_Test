extends RefCounted

const GameState = preload("res://logic/game_state.gd")
const DungeonGen = preload("res://logic/dungeon_gen.gd")

var width := 48
var height := 32
var tiles := PackedByteArray()
var stairs_pos := Vector2i.ZERO
var enemies : Array[Vector2i]
var chests : Array[Vector2i]
var player_start := Vector2i.ZERO
var map_seed: int

static func generate(seed_value: int) -> RefCounted:
	var map = load("res://logic/map_data.gd").new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tmp := GameState.new()
	DungeonGen.generate(tmp, rng)

	map.map_seed = seed_value
	map.width = tmp.width
	map.height = tmp.height
	map.tiles = tmp.tiles
	map.player_start = tmp.player_pos
	tmp.stairs_pos = DungeonGen.random_free_floor(tmp, rng)
	map.stairs_pos = tmp.stairs_pos

	for _i in 5:
		var p := DungeonGen.random_free_floor(tmp, rng)
		tmp.chests[p] = true
		map.chests.append(p)
	for _i in 12:
		var p := DungeonGen.random_free_floor(tmp, rng)
		tmp.chests[p] = true
		map.enemies.append(p)
	return map
