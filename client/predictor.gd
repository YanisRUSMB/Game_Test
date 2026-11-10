extends Node

signal intent_ready(intent: Dictionary)      # vers le backend
signal display_ready(snapshot: Dictionary)   # vers l'affichage

const Movement = preload("res://shared/movement.gd")
const Defs = preload("res://shared/defs.gd")

var _last_snap := {}
var _predicted_pos := Vector2i.ZERO
var _pending: Array[Dictionary] = []


func send(intent: Dictionary) -> void:
	if _can_predict(intent):
		if intent.has("seq"):
			_pending.append(intent)         # 1. on la garde pour pouvoir la rejouer
		var dir: Vector2i = intent["dir"]
		if Movement.can_move(_last_snap, _predicted_pos, dir):
			_predicted_pos += dir           # 2. on avance tout de suite
			_show()
	intent_ready.emit(intent)               # 3. le serveur la reçoit dans tous les cas

func on_snapshot(snap: Dictionary) -> void:
	_last_snap = snap
	var ack: int = snap.get("ack", 0)
	var still_pending: Array[Dictionary] = []
	for a in _pending:
		if a["seq"] > ack:
			still_pending.append(a)
	_pending = still_pending
	var pos: Vector2i = snap["player_pos"]
	for intention in still_pending:
		var dir: Vector2i = intention["dir"]
		if Movement.can_move(snap, pos, dir):
			pos += dir
	_predicted_pos = pos
	_show()
	
func _can_predict(intent: Dictionary) -> bool:
	if _last_snap.is_empty() or _last_snap["game_over"]:
		return false
	return intent.get("type") == Defs.INTENT_MOVE

func _show() -> void:
	var s := _last_snap.duplicate()
	s["player_pos"] = _predicted_pos
	display_ready.emit(s)
