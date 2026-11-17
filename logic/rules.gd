extends RefCounted

const Defs = preload("res://shared/defs.gd")
const GameState = preload("res://logic/game_state.gd")
const DungeonGen = preload("res://logic/dungeon_gen.gd")
const LootTable = preload("res://logic/loot_table.gd")
const MapData = preload("res://logic/map_data.gd")

const CHESTS_PER_FLOOR := 5
const ENEMY_SIGHT := 8
const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


## Ancienne version (le donjon est généré ici). Plus utilisée par le serveur,
## gardée pour l'instant au cas où.
static func new_game(state: GameState, rng: RandomNumberGenerator) -> Array:
	state.depth = 1
	state.game_over = false
	state.reset_player()
	return new_floor(state, rng)


## Nouvelle partie sur une carte fournie par le serveur (ou le backend local).
static func new_game_on(state: GameState, map: MapData) -> Array:
	state.depth = 1
	state.game_over = false
	state.reset_player()
	return enter_map(state, map)


## Place le joueur sur une carte et prépare SON état.
## La carte est partagée : elle ne doit jamais être modifiée.
static func enter_map(state: GameState, map: MapData) -> Array:
	state.height = map.height
	state.width = map.width
	state.stairs_pos = map.stairs_pos
	state.tiles = map.tiles
	state.player_pos = map.player_start
	state.chests.clear()
	state.enemies.clear()

	for chest in map.chests:
		state.chests[chest] = true

	var count := mini(3 + state.depth, map.enemies.size())
	for i in count:
		var pos := map.enemies[i]
		state.enemies[state.next_enemy_id] = {"pos": pos, "hp": 4 + 2 * state.depth, "atk": 1 + state.depth}
		state.next_enemy_id += 1

	return [{"type": "floor", "text": "Étage %d" % state.depth}]


static func new_floor(state: GameState, rng: RandomNumberGenerator) -> Array:
	state.chests.clear()
	state.enemies.clear()
	state.stairs_pos = Vector2i.ZERO
	DungeonGen.generate(state, rng)
	state.stairs_pos = DungeonGen.random_free_floor(state, rng)
	for _i in CHESTS_PER_FLOOR:
		state.chests[DungeonGen.random_free_floor(state, rng)] = true
	for _i in 3 + state.depth:
		var pos := DungeonGen.random_free_floor(state, rng)
		state.enemies[state.next_enemy_id] = {"pos": pos, "hp": 4 + 2 * state.depth, "atk": 1 + state.depth}
		state.next_enemy_id += 1
	return [{"type": "floor", "text": "Étage %d" % state.depth}]


## L'intention vient du réseau : on ne fait AUCUNE confiance à son contenu.
## On vérifie le type de chaque champ avant de l'utiliser.
static func apply(state: GameState, intent: Dictionary, rng: RandomNumberGenerator) -> Array:
	var type = intent.get("type")
	if typeof(type) != TYPE_STRING:
		return []
	if type == Defs.INTENT_RESTART:
		# Les règles signalent ; le serveur choisira la carte.
		return [{"type": "restart", "text": "Nouvelle partie"}]
	if type == Defs.INTENT_MOVE and not state.game_over:
		var dir = intent.get("dir")
		if typeof(dir) != TYPE_VECTOR2I or absi(dir.x) + absi(dir.y) != 1:
			return []  # intention invalide : refusée
		return _move(state, dir, rng)
	return []


static func _move(state: GameState, dir: Vector2i, rng: RandomNumberGenerator) -> Array:
	var target := state.player_pos + dir
	var eid := state.enemy_at(target)
	if eid != -1:
		return _player_attacks(state, eid)
	if not state.is_walkable(target):
		return []
	state.player_pos = target
	var events := []
	if state.chests.has(target):
		state.chests.erase(target)
		var item := LootTable.roll(rng)
		events.append({"type": "loot", "item": item["id"], "text": LootTable.apply_item(state, item, rng)})
	if target == state.stairs_pos:
		state.depth += 1
		# Les règles signalent ; le serveur choisira la carte suivante.
		events.append({"type": "stairs", "text": "Tu descends"})
	return events


static func _player_attacks(state: GameState, eid: int) -> Array:
	var e: Dictionary = state.enemies[eid]
	var dmg: int = state.player["atk"]
	e["hp"] -= dmg
	if e["hp"] > 0:
		return [{"type": "hit", "text": "Tu frappes : -%d PV" % dmg}]
	state.enemies.erase(eid)
	var xp := 4 + 2 * state.depth
	state.player["xp"] += xp
	var events := [{"type": "kill", "text": "Ennemi vaincu (+%d XP)" % xp}]
	events.append_array(_check_level_up(state))
	return events


static func _check_level_up(state: GameState) -> Array:
	var events := []
	var p := state.player
	while p["xp"] >= p["level"] * 10:
		p["xp"] -= p["level"] * 10
		p["level"] += 1
		p["max_hp"] += 5
		p["atk"] += 1
		p["hp"] = p["max_hp"]
		events.append({"type": "level_up", "text": "Niveau %d !" % p["level"]})
	return events


static func tick_enemies(state: GameState, rng: RandomNumberGenerator) -> Array:
	if state.game_over:
		return []
	var events := []
	for eid in state.enemies.keys():
		var e: Dictionary = state.enemies[eid]
		var delta: Vector2i = state.player_pos - e["pos"]
		var dist := absi(delta.x) + absi(delta.y)
		if dist == 1:
			var dmg := maxi(1, e["atk"] - state.player["def"])
			state.player["hp"] -= dmg
			events.append({"type": "hurt", "text": "Un ennemi te frappe : -%d PV" % dmg})
			if state.player["hp"] <= 0:
				state.player["hp"] = 0
				state.game_over = true
				events.append({"type": "dead", "text": "Mort à l'étage %d. Appuie sur R." % state.depth})
				return events
		elif dist <= ENEMY_SIGHT:
			_chase(state, eid, delta)
		else:
			_try_step(state, eid, DIRS[rng.randi_range(0, 3)])
	return events


static func _chase(state: GameState, eid: int, delta: Vector2i) -> void:
	var sx := signi(delta.x)
	var sy := signi(delta.y)
	var options := [Vector2i(sx, 0), Vector2i(0, sy)]
	if absi(delta.y) > absi(delta.x):
		options.reverse()
	for d in options:
		if d != Vector2i.ZERO and _try_step(state, eid, d):
			return


static func _try_step(state: GameState, eid: int, d: Vector2i) -> bool:
	var e: Dictionary = state.enemies[eid]
	var target: Vector2i = e["pos"] + d
	if not state.is_walkable(target) or target == state.player_pos or state.enemy_at(target) != -1:
		return false
	e["pos"] = target
	return true
