extends Node

signal intent_sent(intent: Dictionary)

const Defs = preload("res://shared/defs.gd")
const REPEAT := 0.12
const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var bot := "--bot" in OS.get_cmdline_user_args()
var _cooldown := 0.0
var _held: Array[Vector2i] = []
var _last_dir := Vector2i.ZERO  

func _process(delta: float) -> void:
	_cooldown -= delta
	if bot:
		if _cooldown <= 0.0:
			_cooldown = REPEAT
			intent_sent.emit({"type": Defs.INTENT_MOVE, "dir": DIRS.pick_random()})
		return
	if _held.is_empty():
		_cooldown = 0.0
		_last_dir = Vector2i.ZERO
		return
	var dir: Vector2i = _held.back()
	if dir != _last_dir or _cooldown <= 0.0:
		_cooldown = REPEAT
		_last_dir = dir
		intent_sent.emit({"type": Defs.INTENT_MOVE, "dir": dir})

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or event.echo:
		return
	if event.pressed and event.physical_keycode == KEY_R:
		restart()
		return
	var d := _dir_for_key(event.physical_keycode)
	if d == Vector2i.ZERO:
		return
	_held.erase(d)              # au cas où elle serait déjà dans la liste
	if event.pressed:
		_held.append(d)         # pressée : elle devient la plus récente


func _dir_for_key(code: Key) -> Vector2i:
	match code:
		KEY_A, KEY_LEFT:
			return Vector2i.LEFT
		KEY_D, KEY_RIGHT:
			return Vector2i.RIGHT
		KEY_W, KEY_UP:
			return Vector2i.UP
		KEY_S, KEY_DOWN:
			return Vector2i.DOWN
	return Vector2i.ZERO

func restart() -> void:
	intent_sent.emit({"type": Defs.INTENT_RESTART})
