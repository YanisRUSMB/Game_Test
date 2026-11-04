extends Node

signal snapshot_ready(snapshot: Dictionary)
signal status_changed(text: String)


func start(address: String, port: int) -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		status_changed.emit("Erreur réseau : %s" % error_string(err))
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(func(): status_changed.emit("Connecté à %s:%d" % [address, port]))
	multiplayer.connection_failed.connect(func(): status_changed.emit("Connexion échouée"))
	multiplayer.server_disconnected.connect(func(): status_changed.emit("Serveur déconnecté"))
	Net.snapshot_received.connect(func(s: Dictionary): snapshot_ready.emit(s))
	status_changed.emit("Connexion à %s:%d…" % [address, port])


func send_intent(intent: Dictionary) -> void:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	Net.submit_intent.rpc_id(1, intent)  # 1 = toujours le serveur
