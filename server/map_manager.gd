extends RefCounted
## GÉNÉRIQUE — Registre des cartes actives.

const MapData = preload("res://logic/map_data.gd")

var max_maps := 1000
var _maps := {}      # seed -> {"map": MapData, "players": nombre de joueurs dessus}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


## Donne une carte à un joueur.
## exclude_seed : carte à éviter si possible (celle qu'il vient de quitter).
func acquire(exclude_seed: int = -1) -> RefCounted:
	# Cas 1 : il reste de la place → une carte neuve
	if _maps.size() < max_maps:
		var seed_value := _new_seed()
		var map = MapData.generate(seed_value)
		_maps[seed_value] = {"map": map, "players": 1}
		return map

	# Cas 2 : serveur plein → on partage une carte existante (sauf exclude_seed)
	var fewest := -1
	for s in _maps:
		if s == exclude_seed:
			continue
		var n: int = _maps[s]["players"]
		if fewest == -1 or n < fewest:
			fewest = n

	var candidates := []
	for s in _maps:
		if s != exclude_seed and _maps[s]["players"] == fewest:
			candidates.append(s)

	# Seule carte possible = celle qu'on voulait éviter : pas le choix
	if candidates.is_empty():
		candidates.append(exclude_seed)

	var chosen = candidates.pick_random()
	_maps[chosen]["players"] += 1
	return _maps[chosen]["map"]


## Rouvre la carte d'une seed précise (joueur qui revient).
## Renvoie null si elle n'est pas active et que le serveur est plein.
func acquire_seed(seed_value: int) -> RefCounted:
	# Déjà en mémoire (quelqu'un joue dessus) : on la partage.
	if _maps.has(seed_value):
		_maps[seed_value]["players"] += 1
		return _maps[seed_value]["map"]
	# Plus de place pour une carte de plus : on ne dépasse pas le plafond.
	if _maps.size() >= max_maps:
		return null
	# Sinon, on la régénère : même seed, donc exactement la même carte.
	var map = MapData.generate(seed_value)
	_maps[seed_value] = {"map": map, "players": 1}
	return map


## Un joueur quitte cette carte. S'il n'y a plus personne dessus, on la retire.
func release(map) -> void:
	if map == null or not _maps.has(map.map_seed):
		return
	var entry: Dictionary = _maps[map.map_seed]
	entry["players"] -= 1
	if entry["players"] <= 0:
		_maps.erase(map.map_seed)


func active_maps() -> int:
	return _maps.size()


## Tire une seed qui n'est utilisée par aucune carte active.
func _new_seed() -> int:
	var s := _rng.randi()
	while _maps.has(s):
		s = _rng.randi()
	return s
