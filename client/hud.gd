extends CanvasLayer

const LOG_SIZE := 8

var _log: Array[String] = []
var _status := ""
var _snap := {}

@onready var label: Label = $Label


func set_status(text: String) -> void:
	_status = text
	_refresh()


func render(snap: Dictionary) -> void:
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
	label.text = head + "Étage %d\nPV %d / %d\nATK %d    DEF %d\nNiveau %d  (%d / %d XP)\nOr %d\n\n%s\n\nFlèches ou WASD : bouger / attaquer\nR : recommencer\n\nBleu : toi   Rouge : ennemi\nOrange : coffre   Jaune : escalier" % [
		_snap["depth"], p["hp"], p["max_hp"], p["atk"], p["def"],
		p["level"], p["xp"], p["level"] * 10, p["gold"],
		"\n".join(PackedStringArray(_log)),
	]
