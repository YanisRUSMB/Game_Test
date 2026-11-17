extends RefCounted

const MetricsLog = preload("res://shared/metrics_log.gd")


static func get_token() -> String:
	var path := _path()
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var token := f.get_as_text().strip_edges()
			if token.length() == 32 and token.is_valid_hex_number():
				return token
	var new_token := Crypto.new().generate_random_bytes(16).hex_encode()
	var w := FileAccess.open(path, FileAccess.WRITE)
	if w != null:
		w.store_string(new_token)
	return new_token


## Avec --profile=NOM, chaque profil a son propre jeton.
static func _path() -> String:
	var profile := MetricsLog.arg("--profile", "")
	if profile == "":
		return "user://player_id.txt"
	return "user://player_id_%s.txt" % profile.validate_filename()
