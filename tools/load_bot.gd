extends Node
## OUTIL DE TEST — Un joueur simulé, très léger.
## Il a son propre MultiplayerAPI (sa propre connexion au serveur) et son
## propre nœud "Net", mais partage le processus avec des centaines d'autres bots.

const NetScript = preload("res://shared/net.gd")
const Defs = preload("res://shared/defs.gd")
const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var got_snapshot := false      # a reçu au moins un snapshot (donc est bien en jeu)
var _net: Node
var _token := ""
var _move_every := 0.12
var _cooldown := 0.0
var _next_seq := 1
var _sent_at := {}             # seq -> instant d'envoi (µs)
var _game_over := false
var _restart_sent := false
var _sink: Object              # le gestionnaire, qui collecte les latences


func setup(address: String, port: int, move_every: float, sink: Object) -> void:
	_move_every = move_every
	_cooldown = randf() * move_every          # on décale les bots pour éviter qu'ils jouent tous en même temps
	_sink = sink
	_token = Crypto.new().generate_random_bytes(16).hex_encode()
	# Un MultiplayerAPI rien que pour ce bot, rattaché à SA branche de l'arbre.
	# Les RPC utilisent alors des chemins relatifs à cette branche : "Net".
	get_tree().set_multiplayer(SceneMultiplayer.new(), get_path())
	_net = NetScript.new()
	_net.name = "Net"
	add_child(_net)
	_net.snapshot_received.connect(_on_snapshot)
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, port) != OK:
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(func(): _net.hello.rpc_id(1, _token))


func _process(delta: float) -> void:
	if not got_snapshot:
		return
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	_cooldown = _move_every
	if _game_over:
		if not _restart_sent:
			_restart_sent = true
			_net.submit_intent.rpc_id(1, {"type": Defs.INTENT_RESTART})
		return
	var intent := {"type": Defs.INTENT_MOVE, "dir": DIRS.pick_random(), "seq": _next_seq}
	_sent_at[_next_seq] = Time.get_ticks_usec()
	_next_seq += 1
	_net.submit_intent.rpc_id(1, intent)


func _on_snapshot(snap: Dictionary) -> void:
	got_snapshot = true
	_game_over = snap["game_over"]
	if not _game_over:
		_restart_sent = false
	var ack: int = snap.get("ack", 0)
	var now := Time.get_ticks_usec()
	for seq in _sent_at.keys():
		if seq <= ack:
			_sink.record_rtt((now - int(_sent_at[seq])) / 1000.0)
			_sent_at.erase(seq)
