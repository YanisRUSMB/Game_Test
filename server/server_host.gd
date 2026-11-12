extends Node

const GameState = preload("res://logic/game_state.gd")
const Rules = preload("res://logic/rules.gd")
const Snapshot = preload("res://logic/snapshot.gd")
const MetricsLog = preload("res://shared/metrics_log.gd")
const MapManager = preload("res://server/map_manager.gd")

const ENEMY_TICK := 0.4
const MAX_CLIENTS := 4095

var sessions := {}   # peer_id -> {"state": GameState, "rng": RandomNumberGenerator, "ack": int, "map": MapData}
var _acc := 0.0
var maps := MapManager.new()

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
	maps.max_maps = int(MetricsLog.arg("--max-maps", "1000"))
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
	var map = maps.acquire()
	sessions[peer_id] = {"state": state, "rng": rng, "ack": 0, "map": map}
	print("[serveur] joueur %d connecté → carte %d" % [peer_id, map.map_seed])
	_print_status()
	_send(peer_id, Rules.new_game_on(state, map))


func _on_peer_disconnected(peer_id: int) -> void:
	if not sessions.has(peer_id):
		return
	maps.release(sessions[peer_id]["map"])
	sessions.erase(peer_id)
	print("[serveur] joueur %d parti" % peer_id)
	_print_status()

func _print_status() -> void:
	print("[serveur] %d joueur(s), %d/%d carte(s) active(s)" % [sessions.size(), maps.active_maps(), maps.max_maps])

func _handle_map_change(s: Dictionary, events: Array) -> void:
	for e in events.duplicate():
		var type = e["type"]
		if type != "stairs" and type != "restart":
			continue
		var old = s["map"]
		maps.release(old)                        # 1. libérer d'abord : ça peut faire une place
		var map = maps.acquire(old.map_seed)     # 2. puis une carte, si possible pas la même
		s["map"] = map
		if type == "stairs":
			events.append_array(Rules.enter_map(s["state"], map))
		else:
			events.append_array(Rules.new_game_on(s["state"], map))
		print("[serveur] carte %d → carte %d" % [old.map_seed, map.map_seed])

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
	_handle_map_change(s, events)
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
