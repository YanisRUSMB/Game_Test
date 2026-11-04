extends RefCounted

const GameState = preload("res://logic/game_state.gd")

const TABLE := [
	{"id": "potion", "name": "Potion de soin", "weight": 40},
	{"id": "gold", "name": "Bourse d'or", "weight": 30},
	{"id": "sword", "name": "Épée affûtée", "weight": 15},
	{"id": "armor", "name": "Pièce d'armure", "weight": 12},
	{"id": "elixir", "name": "Élixir de vie", "weight": 3},
]


static func roll(rng: RandomNumberGenerator) -> Dictionary:
	var total := 0
	for e in TABLE:
		total += e["weight"]
	var r := rng.randi_range(1, total)
	for e in TABLE:
		r -= e["weight"]
		if r <= 0:
			return e
	return TABLE[0]


static func apply_item(state: GameState, item: Dictionary, rng: RandomNumberGenerator) -> String:
	var p := state.player
	match item["id"]:
		"potion":
			p["hp"] = mini(p["max_hp"], p["hp"] + 8)
			return "Coffre : Potion de soin (+8 PV)"
		"gold":
			var amount := rng.randi_range(5, 15) * state.depth
			p["gold"] += amount
			return "Coffre : Bourse d'or (+%d or)" % amount
		"sword":
			p["atk"] += 1
			return "Coffre : Épée affûtée (+1 ATK)"
		"armor":
			p["def"] += 1
			return "Coffre : Pièce d'armure (+1 DEF)"
		"elixir":
			p["max_hp"] += 5
			p["hp"] = p["max_hp"]
			return "Coffre : Élixir de vie (+5 PV max, soins complets)"
	return "Coffre vide"
