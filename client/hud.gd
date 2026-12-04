extends CanvasLayer

const LOG_SIZE := 8

var _log: Array[String] = []
var _status := ""
var _snap := {}
var _latency := 0.0
var _samples: Array[float] = []

@onready var label: Label = $Label


func set_status(text: String) -> void:
	_status = text
	_refresh()


func render(snap: Dictionary) -> void:
	print("[hud] render")
	_snap = snap
	for e in snap["events"]:
		_log.append(e["text"])
	while _log.size() > LOG_SIZE:
		_log.pop_front()
	_refresh()


func _refresh() -> void:
	var head := (_status + "\n\n") if _status != "" else ""
	if _snap.is_empty():
		label.text = head
		return
	var p: Dictionary = _snap["player"]
	label.text = head + "Étage %d\nPV %d / %d\nATK %d    DEF %d\nNiveau %d  (%d / %d XP)\nOr %d\nLatence : %.1f ms\n\n%s\n\nFlèches ou WASD : bouger / attaquer\nR : recommencer\n\nBleu : toi   Rouge : ennemi\nOrange : coffre   Jaune : escalier" % [
		_snap["depth"], p["hp"], p["max_hp"], p["atk"], p["def"],
		p["level"], p["xp"], p["level"] * 10, p["gold"],
		_latency,
		"\n".join(PackedStringArray(_log)),
		]

func set_latency(ms: float) -> void:
	_samples.append(ms)
	if _samples.size() > 10:
		_samples.pop_front()
	var total := 0.0
	for s in _samples:
		total += s
	_latency = total / _samples.size()
	_refresh()  
	
