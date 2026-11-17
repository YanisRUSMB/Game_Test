extends Node
## Lancé avec l'argument --local. Exclu de l'export client.


signal snapshot_ready(snapshot: Dictionary)

const GameState = preload("res://logic/game_state.gd")
const Rules = preload("res://logic/rules.gd")
const Snapshot = preload("res://logic/snapshot.gd")
const MapData = preload("res://logic/map_data.gd")

const ENEMY_TICK := 0.4

var state: GameState
var map_data: MapData
var rng := RandomNumberGenerator.new()
var _acc := 0.0
var _ack := 0


func start(game_seed: int) -> void:
	rng.seed = game_seed
	state = GameState.new()
	_publish(Rules.new_game_on(state, MapData.generate(rng.randi())))


func send_intent(intent: Dictionary) -> void:
	var seq = intent.get("seq")
	if typeof(seq) == TYPE_INT:
		_ack = seq
	var events := Rules.apply(state, intent, rng)
	for e in events.duplicate():
		var type = e["type"]
		if type == "stairs":
			events.append_array(Rules.enter_map(state, MapData.generate(rng.randi())))
		elif type == "restart":
			events.append_array(Rules.new_game_on(state, MapData.generate(rng.randi())))
	_publish(events)
 
func _process(delta: float) -> void:
	if state == null:
		return
	_acc += delta
	if _acc >= ENEMY_TICK:
		_acc -= ENEMY_TICK
		_publish(Rules.tick_enemies(state, rng))


func _publish(events: Array) -> void:
	var snap := Snapshot.build(state, events, true)
	snap["ack"] = _ack
	snapshot_ready.emit(snap)
