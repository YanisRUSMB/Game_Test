extends Node
## GÉNÉRIQUE (sauf les appels à Rules et SaveData, propres au jeu)
## Serveur : une session par joueur identifié, des cartes partagées par seed,
## des sauvegardes gardées une semaine après le départ du joueur.

const GameState = preload("res://logic/game_state.gd")
const Rules = preload("res://logic/rules.gd")
const Snapshot = preload("res://logic/snapshot.gd")
const SaveData = preload("res://logic/save_data.gd")
const MetricsLog = preload("res://shared/metrics_log.gd")
const MapManager = preload("res://server/map_manager.gd")
const SaveStore = preload("res://server/save_store.gd")
const AssetCatalog = preload("res://server/asset_catalog.gd")

const ENEMY_TICK := 0.4
const MAX_CLIENTS := 4095          # le maximum permis par ENet
const AUTOSAVE_EVERY := 60.0       # secondes entre deux sauvegardes automatiques
const CLEANUP_EVERY := 3600.0      # secondes entre deux nettoyages (1 heure)
const SAVE_DAYS := 7               # durée de vie d'une sauvegarde sans retour du joueur
const CHUNK_SIZE := 16384        # 16 Ko par morceau
const UPLOAD_RATE := 3 * 1048576
const MAX_CREDIT := CHUNK_SIZE * 8

# peer_id -> {"token": String, "state": GameState, "rng": RandomNumberGenerator,
#             "ack": int, "map": MapData}
var sessions := {}
var maps := MapManager.new()
var save_ttl := SAVE_DAYS * 86400.0  # en secondes ; réglable avec --save-ttl=

var _acc := 0.0
var _autosave_acc := 0.0
var _cleanup_acc := 0.0
var upload_rate := float(UPLOAD_RATE)   # octets/s par joueur ; réglable avec --upload-rate=

# Mesures (activées avec --metrics)
var _log: MetricsLog = null
var _metrics_acc := 0.0
var _logic_usec := 0
var _intents := 0
var _start_usec := 0


func start(port: int) -> Error:
	upload_rate = float(MetricsLog.arg("--upload-rate", str(UPLOAD_RATE)))
	var bandwidth := int(MetricsLog.arg("--bandwidth", "0"))
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS, 0, 0, bandwidth)
	if err != OK:
		printerr("[serveur] impossible d'ouvrir le port %d : %s" % [port, error_string(err)])
		return err
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Net.server_handler = self
	maps.max_maps = int(MetricsLog.arg("--max-maps", "1000"))
	save_ttl = float(MetricsLog.arg("--save-ttl", str(save_ttl)))
	if "--metrics" in OS.get_cmdline_user_args():
		_log = MetricsLog.new()
		_log.open("server_%s.csv" % MetricsLog.arg("--tag", "test"),
			"t_s,sessions,intents_per_s,logic_ms_per_s,frame_ms,mem_static_mb,sent_kb_per_s,recv_kb_per_s")
		_start_usec = Time.get_ticks_usec()
	AssetCatalog.build_index()
	print("[serveur] en écoute sur le port %d (%d cartes max)" % [port, maps.max_maps])
	print("[serveur] bande passante : %d KB/s" % bandwidth)
	_cleanup()
	return OK


# ---------------------------------------------------------------- connexions


func _on_peer_connected(peer_id: int) -> void:
	var p := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(peer_id)
	if p != null:
		p.set_timeout(32, 3000, 6000)
	print("[serveur] connexion %d, en attente de son identifiant" % peer_id)


## Le client se présente avec son jeton permanent.
func on_hello(peer_id: int, token) -> void:
	# Déjà présenté : un deuxième "bonjour" ne doit pas donner une deuxième carte.
	if sessions.has(peer_id):
		return
	# Le jeton vient du réseau et servira de nom de fichier : on le vérifie.
	if typeof(token) != TYPE_STRING or token.length() != 32 or not token.is_valid_hex_number():
		print("[serveur] connexion %d refusée : identifiant invalide" % peer_id)
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)
		return
	# Le même joueur ne peut pas jouer deux fois en même temps.
	for other in sessions.values():
		if other["token"] == token:
			print("[serveur] connexion %d refusée : ce joueur est déjà connecté" % peer_id)
			multiplayer.multiplayer_peer.disconnect_peer(peer_id)
			return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var state := GameState.new()
	var map = null
	var events := []
	

	var data := SaveStore.load_data(token)
	if SaveData.is_valid(data):
		# Il revient : on essaie de rouvrir SA carte.
		map = maps.acquire_seed(data["map_seed"])
		if map != null:
			events = SaveData.restore(state, map, data, true)
		else:
			map = maps.acquire()     # serveur plein : une autre carte, progression gardée
			events = SaveData.restore(state, map, data, false)
		print("[serveur] joueur %s… revient → carte %d" % [token.left(6), map.map_seed])
	else:
		# Nouveau joueur (ou sauvegarde supprimée) : nouvelle partie.
		map = maps.acquire()
		events = Rules.new_game_on(state, map)
		print("[serveur] joueur %s… nouveau → carte %d" % [token.left(6), map.map_seed])

	sessions[peer_id] = {"token": token, "state": state, "rng": rng, "ack": 0, "map": map, "map_sent": -1, "uploads": [], "upload_credit": 0.0}
	_print_status()
	_send_manifest(peer_id, sessions[peer_id])
	_send(peer_id, events)


## Déconnexion : on sauvegarde, puis on rend la carte au registre.
func _on_peer_disconnected(peer_id: int) -> void:
	if not sessions.has(peer_id):
		return                   # il n'avait jamais dit bonjour : rien à faire
	var s: Dictionary = sessions[peer_id]
	_save_session(s)
	maps.release(s["map"])
	sessions.erase(peer_id)
	print("[serveur] joueur %s… parti, partie sauvegardée" % s["token"].left(6))
	_print_status()


func _print_status() -> void:
	print("[serveur] %d joueur(s), %d/%d carte(s) active(s)" % [sessions.size(), maps.active_maps(), maps.max_maps])


# ---------------------------------------------------------------- sauvegardes

func _save_session(s: Dictionary) -> void:
	var state: GameState = s["state"]
	if state.game_over:
		SaveStore.delete(s["token"])   # partie perdue : il recommencera de zéro
	else:
		SaveStore.save(s["token"], SaveData.make(state, s["map"].map_seed))


## Sauvegarde tout le monde (si le serveur s'arrête brutalement, on perd au
## plus AUTOSAVE_EVERY secondes de progression).
func _autosave() -> void:
	for s in sessions.values():
		_save_session(s)


func _cleanup() -> void:
	var removed := SaveStore.cleanup(save_ttl)
	print("[serveur] nettoyage : %d sauvegarde(s) expirée(s) supprimée(s)" % removed)


# ---------------------------------------------------------------- jeu

func _handle_map_change(peer_id: int, s: Dictionary, events: Array) -> void:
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
		_send_manifest(peer_id, s)
		print("[serveur] carte %d → carte %d" % [old.map_seed, map.map_seed])


func on_intent(peer_id: int, intent: Dictionary) -> void:
	if not sessions.has(peer_id):
		return                   # pas encore présenté : on ignore
	var s: Dictionary = sessions[peer_id]
	var seq = intent.get("seq")
	if typeof(seq) == TYPE_INT and seq > s["ack"]:
		s["ack"] = seq
	_intents += 1
	var t0 := Time.get_ticks_usec()
	var events := Rules.apply(s["state"], intent, s["rng"])
	_handle_map_change(peer_id, s, events)
	_logic_usec += Time.get_ticks_usec() - t0
	_send(peer_id, events)


func _process(delta: float) -> void:
	_record_metrics(delta)
	_pump_uploads(delta)

	_autosave_acc += delta
	if _autosave_acc >= AUTOSAVE_EVERY:
		_autosave_acc = 0.0
		_autosave()

	_cleanup_acc += delta
	if _cleanup_acc >= CLEANUP_EVERY:
		_cleanup_acc = 0.0
		_cleanup()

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
	var p := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(peer_id)
	if p == null or p.get_state() != ENetPacketPeer.STATE_CONNECTED:
		return
	var s: Dictionary = sessions[peer_id]
	# La carte n'est envoyée que si ce client ne l'a pas encore.
	# On compare des seeds, mais la seed elle-même ne part jamais chez le client.
	var current_seed: int = s["map"].map_seed
	var include_map: bool = s["map_sent"] != current_seed
	var snap := Snapshot.build(s["state"], events, include_map)
	if include_map:
		s["map_sent"] = current_seed
	snap["ack"] = s["ack"]
	Net.push_snapshot.rpc_id(peer_id, snap)

func _send_manifest(peer_id: int, s: Dictionary) -> void:
	var manifest := AssetCatalog.manifest_for_depth(s["state"].depth)
	var allowed := {}
	for item in manifest:
		allowed[item["id"]] = true
	s["allowed"] = allowed
	var kept := []
	for upload in s["uploads"]:
		if allowed.has(upload["id"]):
			kept.append(upload)
	s["uploads"] = kept
	Net.push_manifest.rpc_id(peer_id, manifest)

## Le client demande des assets. On ne fait confiance à rien.
func on_request_assets(peer_id: int, ids) -> void:
	# 1. Pas de session = pas de manifeste = aucun droit.
	if not sessions.has(peer_id):
		return
	var s: Dictionary = sessions[peer_id]
	# 2. ids vient du réseau : on vérifie que c'est une liste, de taille raisonnable.
	if typeof(ids) != TYPE_ARRAY:
		return
	if ids.size() > s["allowed"].size():
		print("[assets] demande refusée : trop d'identifiants (%d)" % ids.size())
		return
	for id in ids:
		if typeof(id) != TYPE_STRING:
			continue
		if not s["allowed"].has(id):
			print("[assets] refusé : %s… n'est pas dans le manifeste de ce joueur" % id.left(8))
			continue
		var already_queued := false
		for up in s["uploads"]:
			if up["id"] == id:
				already_queued = true
				break
		if already_queued:
			continue		
		var rel_path := AssetCatalog.path_for_id(id)
		var entry := AssetCatalog.entry_for_path(rel_path)
		var abs_path := ProjectSettings.globalize_path(AssetCatalog.STORE).path_join(rel_path)
		print("[assets] mise en file de %s (%d octets)" % [rel_path, entry["size"]])
		s["uploads"].append({"id": id, "path": abs_path, "offset": 0, "size": entry["size"], "file": null})

func _pump_uploads(delta: float) -> void:
	for peer_id in sessions:
		var p := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(peer_id)
		if p == null or p.get_state() != ENetPacketPeer.STATE_CONNECTED:
			continue
		var s: Dictionary = sessions[peer_id]
		# Le joueur gagne du "crédit" d'envoi avec le temps qui passe.
		s["upload_credit"] = minf(s["upload_credit"] + delta * upload_rate, MAX_CREDIT)
		while s["upload_credit"] >= CHUNK_SIZE and not s["uploads"].is_empty():
			var up: Dictionary = s["uploads"][0]          # l'asset en cours
			# Le fichier est ouvert une seule fois, au premier morceau.
			if up["file"] == null:
				up["file"] = FileAccess.open(up["path"], FileAccess.READ)
				if up["file"] == null:
					printerr("[assets] impossible de lire %s" % up["path"])
					s["uploads"].pop_front()
					continue
			var f: FileAccess = up["file"]
			f.seek(up["offset"])
			var data := f.get_buffer(CHUNK_SIZE)          # moins de 16 Ko pour le dernier morceau
			Net.push_asset_chunk.rpc_id(peer_id, up["id"], up["offset"], up["size"], data)
			up["offset"] += data.size()
			s["upload_credit"] -= data.size()
			# Tout est parti : on referme le fichier et on passe à l'asset suivant.
			if up["offset"] >= up["size"]:
				up["file"] = null
				s["uploads"].pop_front()
# ---------------------------------------------------------------- mesures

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
