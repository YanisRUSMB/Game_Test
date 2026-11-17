extends RefCounted
## PROPRE AU JEU — Ce qu'on garde d'une partie, et comment on la rétablit.
## On ne sauvegarde PAS la carte : la seed suffit à la régénérer.

const GameState = preload("res://logic/game_state.gd")
const Rules = preload("res://logic/rules.gd")

const VERSION := 1


## Fabrique la sauvegarde d'une instance.
static func make(state: GameState, map_seed: int) -> Dictionary:
	return {
		"version": VERSION,
		"map_seed": map_seed,
		"depth": state.depth,
		"player": state.player.duplicate(),
		"player_pos": state.player_pos,
		"chests": state.chests.keys(),             # les coffres ENCORE fermés
		"enemies": state.enemies.duplicate(true),  # copie profonde : on ne partage rien
		"next_enemy_id": state.next_enemy_id,
	}


## Une sauvegarde lue sur le disque est-elle utilisable ?
static func is_valid(data) -> bool:
	if typeof(data) != TYPE_DICTIONARY or data.get("version") != VERSION:
		return false
	for key in ["map_seed", "depth", "player", "player_pos", "chests", "enemies", "next_enemy_id"]:
		if not data.has(key):
			return false
	return true


## Rétablit une partie.
## same_map = true  : le joueur retrouve SA carte, exactement où il l'avait laissée.
## same_map = false : sa carte n'a pas pu être rouverte (serveur plein) ; il garde
##                    sa progression (étage, stats) mais repart sur une autre carte.
static func restore(state: GameState, map, data: Dictionary, same_map: bool) -> Array:
	state.depth = data["depth"]
	state.player = data["player"]
	state.game_over = false
	state.next_enemy_id = data["next_enemy_id"]
	var events := Rules.enter_map(state, map)   # cases, escalier, coffres et ennemis de départ
	if not same_map:
		return [{"type": "restore", "text": "Partie retrouvée (étage %d), sur une nouvelle carte" % state.depth}]
	# Même carte : on remet l'instance exactement comme elle était.
	state.player_pos = data["player_pos"]
	state.chests.clear()
	for p in data["chests"]:
		state.chests[p] = true
	state.enemies = data["enemies"]
	return [{"type": "restore", "text": "Partie retrouvée (étage %d)" % state.depth}]
