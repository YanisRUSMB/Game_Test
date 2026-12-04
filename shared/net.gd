extends Node

signal snapshot_received(snapshot: Dictionary)
signal manifest_received(manifest: Array)
signal asset_received(id: String, data: PackedByteArray)
signal asset_chunk_received(id: String, offset: int, total: int, data: PackedByteArray)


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
	
@rpc("authority", "call_remote", "reliable")
func push_manifest(manifest: Array) -> void:
	manifest_received.emit(manifest)

@rpc("any_peer", "call_remote", "reliable")
func request_assets(ids) -> void:
	if server_handler == null:
		return
	server_handler.on_request_assets(multiplayer.get_remote_sender_id(), ids)
	
@rpc("authority", "call_remote", "reliable")
func push_asset(id: String, data: PackedByteArray) -> void:
	asset_received.emit(id, data)

@rpc("authority", "call_remote", "reliable", 1)
func push_asset_chunk(id: String, offset: int, total: int, data: PackedByteArray) -> void:
	asset_chunk_received.emit(id, offset, total, data)
