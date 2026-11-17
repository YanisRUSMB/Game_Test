extends RefCounted

const GameState = preload("res://logic/game_state.gd")


static func build(state: GameState, events: Array, include_map: bool) -> Dictionary:
	var enemy_positions := []
	for e in state.enemies.values():
		enemy_positions.append(e["pos"])
	var snapshot:= {
		"depth": state.depth,
		"player_pos": state.player_pos,
		"player": state.player.duplicate(),
		"chests": state.chests.keys(),
		"enemies": enemy_positions,
		"stairs": state.stairs_pos,
		"game_over": state.game_over,
		"events": events,
	}
	if include_map:
		snapshot["width"] = state.width
		snapshot["height"] = state.height
	return snapshot
