extends Node

signal intent_sent(intent: Dictionary)

const Defs = preload("res://shared/defs.gd")
const REPEAT := 0.12
const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var bot := "--bot" in OS.get_cmdline_user_args()
var _cooldown := 0.0


func _process(delta: float) -> void:
	_cooldown -= delta
	var dir := Vector2i.ZERO
	if bot:
		dir = DIRS.pick_random()
	elif Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A):
		dir = Vector2i.LEFT
	elif Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D):
		dir = Vector2i.RIGHT
	elif Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W):
		dir = Vector2i.UP
	elif Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S):
		dir = Vector2i.DOWN
	if dir == Vector2i.ZERO:
		_cooldown = 0.0
		return
	if _cooldown <= 0.0:
		_cooldown = REPEAT
		intent_sent.emit({"type": Defs.INTENT_MOVE, "dir": dir})


func restart() -> void:
	intent_sent.emit({"type": Defs.INTENT_RESTART})


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		restart()
