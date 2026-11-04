extends RefCounted

var _file: FileAccess


func open(file_name: String, header: String) -> bool:
	DirAccess.make_dir_recursive_absolute("user://metrics")
	_file = FileAccess.open("user://metrics/" + file_name, FileAccess.WRITE)
	if _file == null:
		printerr("[mesures] impossible d'ouvrir %s" % file_name)
		return false
	_file.store_line(header)
	_file.flush()
	return true


func write(values: Array) -> void:
	if _file == null:
		return
	_file.store_line(",".join(values.map(func(v): return str(v))))


func flush() -> void:
	if _file != null:
		_file.flush()


## Lit --cle=valeur dans les arguments utilisateur.
static func arg(key: String, default: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	return default
