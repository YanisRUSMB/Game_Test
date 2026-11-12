extends RefCounted
## GÉNÉRIQUE — Registre des cartes actives.

const MapData = preload("res://logic/map_data.gd")

var _maps := {}
var max_maps := 1000
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()

func acquire(exclude_seed: int = -1) -> RefCounted:
	if _maps.size() < max_maps:
		var seed_value := _new_seed()
		var map = MapData.generate(seed_value)
		_maps[seed_value] = {"map": map, "players": 1}
		return map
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
	if candidates.is_empty():
		candidates.append(exclude_seed)
	var chosen = candidates.pick_random()
	_maps[chosen]["players"] += 1
	return _maps[chosen]["map"]

func release(map) -> void:
	if map == null or not _maps.has(map.map_seed):
		return
	var entry: Dictionary = _maps[map.map_seed]
	entry["players"] -= 1
	if entry["players"] <= 0:
		_maps.erase(map.map_seed)

func active_maps() -> int:
	return _maps.size()

func _new_seed() -> int:
	var s := _rng.randi()
	while _maps.has(s):
		s = _rng.randi()
	return s
