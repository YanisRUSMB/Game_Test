extends Node
## Même interface que local_backend.gd (snapshot_ready + send_intent),
## mais toute la logique tourne sur le serveur.
## Le serveur n'envoie la carte qu'au changement : ce backend la garde en
## mémoire et complète chaque snapshot, pour que le reste du client reçoive
## toujours des snapshots complets.

signal snapshot_ready(snapshot: Dictionary)
signal status_changed(text: String)

const Identity = preload("res://client/identity.gd")
const AssetCache = preload("res://client/asset_cache.gd")

var _tiles := PackedByteArray()   # dernière carte reçue
var _width := 0
var cache := AssetCache.new()

func start(address: String, port: int) -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	add_child(cache)
	if err != OK:
		status_changed.emit("Erreur réseau : %s" % error_string(err))
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): print("[client] connexion échouée"))
	multiplayer.server_disconnected.connect(func(): print("[client] serveur déconnecté"))
	Net.snapshot_received.connect(_on_snapshot)
	Net.manifest_received.connect(_on_manifest)
	Net.asset_chunk_received.connect(cache.receive_chunk)
	print("[client] connexion à %s:%d…" % [address, port])


## Connecté : on se présente au serveur avec notre jeton permanent.
func _on_connected() -> void:
	print("[client] connecté au serveur")
	Net.hello.rpc_id(1, Identity.get_token())


## Complète le snapshot avec la carte en mémoire, puis le transmet.
func _on_snapshot(snap: Dictionary) -> void:
	# print("[client] snapshot reçu")
	if snap.has("tiles"):
		# Nouvelle carte : on la garde pour les snapshots suivants.
		_tiles = snap["tiles"]
		_width = snap["width"]	
	elif _width > 0:
		# Snapshot léger : on y remet la carte qu'on connaît déjà.
		snap["tiles"] = _tiles
		snap["width"] = _width
	else:
		return   # pas encore de carte : impossible d'afficher, on attend
	snapshot_ready.emit(snap)

## Le serveur a envoyé la liste des assets de notre étage.
func _on_manifest(manifest: Array) -> void:
	var missing := cache.missing_from(manifest)
	if not missing.is_empty():
		Net.request_assets.rpc_id(1, missing)

func send_intent(intent: Dictionary) -> void:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	Net.submit_intent.rpc_id(1, intent)  # 1 = toujours le serveur
	
func _on_asset(id: String, data: PackedByteArray) -> void:
	print("[assets] %d ms : reçu %s… (%d octets)" % [Time.get_ticks_msec(), id.left(8), data.size()])
