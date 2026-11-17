extends Node
## OUTIL DE TEST — Fait jouer N joueurs simulés dans UN SEUL processus.
## Usage :
##   godot --headless --path . res://tools/load_test.tscn -- --bots=250 --duration=60
## Options : --address=127.0.0.1  --port=7777  --rate=0.12 (s entre deux pas)
##           --spawn=50 (bots connectés par seconde)

const LoadBot = preload("res://tools/load_bot.gd")
const MetricsLog = preload("res://shared/metrics_log.gd")

var _bots: Array[Node] = []
var _rtts := PackedFloat32Array()     # toutes les latences mesurées
var _to_spawn := 0
var _spawn_per_s := 50.0
var _spawn_acc := 0.0
var _duration := 60.0
var _elapsed := 0.0
var _report_acc := 0.0
var _address := "127.0.0.1"
var _port := 7777
var _rate := 0.12
var _closing := false


func _ready() -> void:
	_to_spawn = int(MetricsLog.arg("--bots", "100"))
	_duration = float(MetricsLog.arg("--duration", "60"))
	_address = MetricsLog.arg("--address", "127.0.0.1")
	_port = int(MetricsLog.arg("--port", "7777"))
	_rate = float(MetricsLog.arg("--rate", "0.12"))
	_spawn_per_s = float(MetricsLog.arg("--spawn", "50"))
	print("[charge] %d bots, %.0f s, un pas toutes les %.2f s" % [_to_spawn, _duration, _rate])


## Appelé par chaque bot.
func record_rtt(ms: float) -> void:
	_rtts.append(ms)


func _process(delta: float) -> void:
	_elapsed += delta
	# Connexion progressive : on n'ouvre pas 1000 connexions dans la même image.
	_spawn_acc += delta * _spawn_per_s
	while _spawn_acc >= 1.0 and _bots.size() < _to_spawn:
		_spawn_acc -= 1.0
		var bot := LoadBot.new()
		bot.name = "Bot%d" % _bots.size()
		add_child(bot)
		bot.setup(_address, _port, _rate, self)
		_bots.append(bot)

	_report_acc += delta
	if _report_acc >= 5.0:
		_report_acc = 0.0
		print("[charge] t=%3.0f s  bots en jeu : %d/%d  mesures : %d  latence p95 : %s" % [
			_elapsed, _in_game(), _to_spawn, _rtts.size(), _fmt(_percentile(0.95))])

	if _elapsed >= _duration and not _closing:
		_closing = true
		_summary()
		# Déconnexion propre : le serveur voit partir les joueurs tout de suite
		# (et les sauvegarde), au lieu d'attendre que leurs connexions expirent.
		for b in _bots:
			if b.multiplayer.multiplayer_peer != null:
				b.multiplayer.multiplayer_peer.close()
		get_tree().create_timer(1.0).timeout.connect(get_tree().quit)


func _in_game() -> int:
	var n := 0
	for b in _bots:
		if b.got_snapshot:
			n += 1
	return n


func _percentile(p: float) -> float:
	if _rtts.is_empty():
		return -1.0
	var sorted := _rtts.duplicate()
	sorted.sort()
	return sorted[mini(sorted.size() - 1, int(sorted.size() * p))]


func _fmt(ms: float) -> String:
	return "—" if ms < 0.0 else "%.1f ms" % ms


func _summary() -> void:
	var total := 0.0
	for r in _rtts:
		total += r
	print("")
	print("[charge] ===== RÉSUMÉ =====")
	print("[charge] bots en jeu      : %d / %d" % [_in_game(), _to_spawn])
	print("[charge] mesures          : %d" % _rtts.size())
	if not _rtts.is_empty():
		print("[charge] latence moyenne  : %.1f ms" % (total / _rtts.size()))
		print("[charge] latence médiane  : %s" % _fmt(_percentile(0.5)))
		print("[charge] latence p95      : %s" % _fmt(_percentile(0.95)))
		print("[charge] latence p99      : %s" % _fmt(_percentile(0.99)))
		print("[charge] latence max      : %s" % _fmt(_percentile(1.0)))
