extends RefCounted

const GameState = preload("res://logic/game_state.gd")


static func build(state: GameState, events: Array) -> Dictionary:
	var enemy_positions := []
	for e in state.enemies.values():
		enemy_positions.append(e["pos"])
	return {
		"width": state.width,
		"tiles": state.tiles,
		"depth": state.depth,
		"player_pos": state.player_pos,
		"player": state.player.duplicate(),
		"chests": state.chests.keys(),
		"enemies": enemy_positions,
		"stairs": state.stairs_pos,
		"game_over": state.game_over,
		"events": events,
	}
