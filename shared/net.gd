extends Node

signal snapshot_received(snapshot: Dictionary)

const DEFAULT_PORT := 7777

var server_handler = null

@rpc("any_peer", "call_remote", "reliable")
func hello(token) -> void:
	if server_handler == null:
		return
	server_handler.on_hello(multiplayer.get_remote_sender_id(), token)

@rpc("any_peer", "call_remote", "reliable")
func submit_intent(intent: Dictionary) -> void:
	if server_handler == null:
		return
	server_handler.on_intent(multiplayer.get_remote_sender_id(), intent)


@rpc("authority", "call_remote", "reliable")
func push_snapshot(snapshot: Dictionary) -> void:
	snapshot_received.emit(snapshot)
