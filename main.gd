# res://main.gd
extends Node2D

const NetworkBackend = preload("res://client/network_backend.gd")
const LatencyProbe = preload("res://client/latency_probe.gd")
const Predictor = preload("res://client/predictor.gd")

@onready var view = $DungeonView
@onready var hud = $Hud
@onready var input_reader = $InputReader


func _ready() -> void:
	var args := OS.get_cmdline_user_args()

	if OS.has_feature("dedicated_server") or "--server" in args:
		view.queue_free()
		hud.queue_free()
		input_reader.queue_free()
		var host = load("res://server/server_host.gd").new()
		add_child(host)
		host.start(Net.DEFAULT_PORT)
		return

	var backend
	if "--local" in args:
		backend = load("res://local/local_backend.gd").new()
	else:
		backend = NetworkBackend.new()
	add_child(backend)
	if "cache" in backend:
		view.cache = backend.cache
		backend.cache.texture_ready.connect(view.on_texture_ready)

	var probe = LatencyProbe.new()
	add_child(probe)
	var predictor = Predictor.new()
	add_child(predictor)

	# Les intentions : InputReader -> sonde -> prédicteur -> backend
	input_reader.intent_sent.connect(probe.send)
	probe.intent_ready.connect(predictor.send)
	predictor.intent_ready.connect(backend.send_intent)

	# Les snapshots du serveur : vers la sonde, le prédicteur et le HUD
	backend.snapshot_ready.connect(probe.on_snapshot)
	backend.snapshot_ready.connect(predictor.on_snapshot)
	backend.snapshot_ready.connect(hud.render)
	probe.latency_measured.connect(hud.set_latency)

	# Ce qu'on dessine vient du prédicteur, plus directement du serveur
	predictor.display_ready.connect(view.render)
	
	if "--bot" in args:
		backend.snapshot_ready.connect(_bot_restart)

	if "--local" in args:
		backend.start(12345)
	else:
		backend.start("127.0.0.1", Net.DEFAULT_PORT)


## Un bot mort recommence tout seul, pour que la charge reste constante.
func _bot_restart(snap: Dictionary) -> void:
	if snap["game_over"]:
		input_reader.restart()
