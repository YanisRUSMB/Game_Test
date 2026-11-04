extends RefCounted

const Defs = preload("res://shared/defs.gd")
const GameState = preload("res://logic/game_state.gd")

const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


static func generate(state: GameState, rng: RandomNumberGenerator) -> void:
	state.tiles.resize(state.width * state.height)
	state.tiles.fill(Defs.WALL)
	var start := Vector2i(state.width, state.height) / 2
	var pos := start
	var target := int(state.width * state.height * 0.4)
	var carved := 0
	while carved < target:
		if state.get_tile(pos) == Defs.WALL:
			state.set_tile(pos, Defs.FLOOR)
			carved += 1
		var next: Vector2i = pos + DIRS[rng.randi_range(0, 3)]
		if next.x > 0 and next.y > 0 and next.x < state.width - 1 and next.y < state.height - 1:
			pos = next
	state.player_pos = start


static func random_free_floor(state: GameState, rng: RandomNumberGenerator) -> Vector2i:
	for _i in 10000:
		var p := Vector2i(rng.randi_range(1, state.width - 2), rng.randi_range(1, state.height - 2))
		if state.is_walkable(p) and p != state.player_pos and p != state.stairs_pos \
				and not state.chests.has(p) and state.enemy_at(p) == -1:
			return p
	return state.player_pos
