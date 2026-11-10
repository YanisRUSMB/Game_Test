extends Node

const GameState = preload("res://logic/game_state.gd")
const Rules = preload("res://logic/rules.gd")
const Snapshot = preload("res://logic/snapshot.gd")
const MetricsLog = preload("res://shared/metrics_log.gd")

const ENEMY_TICK := 0.4
const MAX_CLIENTS := 32

var sessions := {}   # peer_id -> {"state": GameState, "rng": RandomNumberGenerator, "ack": int}
var _acc := 0.0

var _log: MetricsLog = null
var _metrics_acc := 0.0
var _logic_usec := 0      # temps passé dans la logique depuis la dernière ligne
var _intents := 0         # intentions reçues depuis la dernière ligne
var _start_usec := 0


func start(port: int) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		printerr("[serveur] impossible d'ouvrir le port %d : %s" % [port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Net.server_handler = self
	if "--metrics" in OS.get_cmdline_user_args():
		_log = MetricsLog.new()
		_log.open("server_%s.csv" % MetricsLog.arg("--tag", "test"),
			"t_s,sessions,intents_per_s,logic_ms_per_s,frame_ms,mem_static_mb,sent_kb_per_s,recv_kb_per_s")
		_start_usec = Time.get_ticks_usec()
	print("[serveur] en écoute sur le port %d" % port)
	return OK


func _on_peer_connected(peer_id: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var state := GameState.new()
	sessions[peer_id] = {"state": state, "rng": rng, "ack": 0}
	print("[serveur] joueur %d connecté (%d session(s))" % [peer_id, sessions.size()])
	_send(peer_id, Rules.new_game(state, rng))


func _on_peer_disconnected(peer_id: int) -> void:
	sessions.erase(peer_id)
	print("[serveur] joueur %d parti (%d session(s))" % [peer_id, sessions.size()])


func on_intent(peer_id: int, intent: Dictionary) -> void:
	if not sessions.has(peer_id):
		return
	var s: Dictionary = sessions[peer_id]
	var seq = intent.get("seq")
	if typeof(seq) == TYPE_INT and seq > s["ack"]:
		s["ack"] = seq          # dernier numéro traité, renvoyé au client
	_intents += 1
	var t0 := Time.get_ticks_usec()
	var events := Rules.apply(s["state"], intent, s["rng"])
	_logic_usec += Time.get_ticks_usec() - t0
	_send(peer_id, events)


func _process(delta: float) -> void:
	_record_metrics(delta)
	_acc += delta
	if _acc < ENEMY_TICK:
		return
	_acc -= ENEMY_TICK
	for peer_id in sessions:
		var s: Dictionary = sessions[peer_id]
		var t0 := Time.get_ticks_usec()
		var events := Rules.tick_enemies(s["state"], s["rng"])
		_logic_usec += Time.get_ticks_usec() - t0
		_send(peer_id, events)


func _send(peer_id: int, events: Array) -> void:
	var s: Dictionary = sessions[peer_id]
	var snap := Snapshot.build(s["state"], events)
	snap["ack"] = s["ack"]
	Net.push_snapshot.rpc_id(peer_id, snap)
	print("taille du snapshot : %d octets" % var_to_bytes(snap).size())


func _record_metrics(delta: float) -> void:
	if _log == null:
		return
	_metrics_acc += delta
	if _metrics_acc < 1.0:
		return
	var host := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).host
	var sent := host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
	var recv := host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)
	_log.write([
		"%.1f" % ((Time.get_ticks_usec() - _start_usec) / 1e6),
		sessions.size(),
		"%.1f" % (_intents / _metrics_acc),
		"%.3f" % (_logic_usec / 1000.0 / _metrics_acc),
		"%.2f" % (Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0),
		"%.2f" % (Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
		"%.2f" % (sent / 1024.0 / _metrics_acc),
		"%.2f" % (recv / 1024.0 / _metrics_acc),
	])
	_log.flush()
	_metrics_acc = 0.0
	_logic_usec = 0
	_intents = 0
