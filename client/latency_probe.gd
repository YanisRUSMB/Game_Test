extends Node

signal intent_ready(intent: Dictionary)
signal latency_measured(ms: float)

const MetricsLog = preload("res://shared/metrics_log.gd")

var _next_seq := 1
var _armed := false           # on ne mesure qu'après le premier snapshot
var _sent_at := {}            # seq -> instant d'envoi (microsecondes)
var _log: MetricsLog = null
var _flush_acc := 0.0


func _ready() -> void:
	if "--metrics" in OS.get_cmdline_user_args():
		_log = MetricsLog.new()
		var tag := MetricsLog.arg("--tag", "test")
		_log.open("client_%s_%d.csv" % [tag, OS.get_process_id()], "seq,rtt_ms")


## Appelé par InputReader : numérote l'intention puis la transmet au backend.
func send(intent: Dictionary) -> void:
	if not _armed:
		intent_ready.emit(intent)
		return
	intent["seq"] = _next_seq
	_sent_at[_next_seq] = Time.get_ticks_usec()
	_next_seq += 1
	intent_ready.emit(intent)


## Appelé à chaque snapshot reçu.
func on_snapshot(snap: Dictionary) -> void:
	_armed = true
	var ack: int = snap.get("ack", 0)
	# Toutes les intentions jusqu'à ack sont traitées : on mesure et on oublie.
	for seq in _sent_at.keys():
		if seq <= ack:
			var rtt_ms := (Time.get_ticks_usec() - int(_sent_at[seq])) / 1000.0
			latency_measured.emit(rtt_ms)
			if _log != null:
				_log.write([seq, "%.2f" % rtt_ms])
			_sent_at.erase(seq)
			print("intention %d confirmée en %.1f ms" % [seq, rtt_ms])
			


func _process(delta: float) -> void:
	_flush_acc += delta
	if _flush_acc >= 1.0:
		_flush_acc = 0.0
		if _log != null:
			_log.flush()
