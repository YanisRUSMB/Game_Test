extends RefCounted

const STORE := "res://asset_store"
const COMMON_DIR := "commun"

static var _by_path := {}
static var _by_id := {}

## Renvoie les chemins des assets nécessaires, relatifs à STORE
## (par exemple "etage_1/ennemi_rat.png").
static func assets_for_depth(depth: int) -> Array[String]:
	var result: Array[String] = []
	result.append_array(_files_in(COMMON_DIR))
	var floor_dir := _floor_dir_for(depth)
	if floor_dir != "":
		result.append_array(_files_in(floor_dir))
	return result

static func _floor_dir_for(depth: int) -> String:
	var root := ProjectSettings.globalize_path(STORE)
	for n in range(depth, 0, -1):          # depth, depth-1, …, 1
		var name := "etage_%d" % n
		if DirAccess.dir_exists_absolute(root.path_join(name)):
			return name
	return ""

static func _files_in(dir_name: String) -> Array[String]:
	var files: Array[String] = []
	var dir_path := ProjectSettings.globalize_path(STORE).path_join(dir_name)
	for file_name in DirAccess.get_files_at(dir_path):
		if file_name.begins_with("."):
			continue
		files.append(dir_name.path_join(file_name))
	files.sort()
	return files

static func manifest_for_depth(depth: int) -> Array[Dictionary]:
	var manifest: Array[Dictionary] = []
	for rel_path in assets_for_depth(depth):
		var abs_path := ProjectSettings.globalize_path(STORE).path_join(rel_path)
		var id_asset := FileAccess.get_sha256(abs_path)
		var length_asset := FileAccess.open(abs_path, FileAccess.READ).get_length()
		var role_asset := rel_path.get_file().get_basename().get_slice("_", 0)
		manifest.append({"id": id_asset, "size": length_asset, "role": role_asset})
	return manifest

static func build_index() -> void:
	_by_path.clear()
	_by_id.clear()
	var store_path := ProjectSettings.globalize_path(STORE)
	for dir_name in DirAccess.get_directories_at(store_path):
		for rel_path in _files_in(dir_name):
			var abs_path := store_path.path_join(rel_path)
			var f := FileAccess.open(abs_path, FileAccess.READ)
			if f == null:
				printerr("[assets] impossible de lire %s" % rel_path)
				continue
			var entry := {
				"id": FileAccess.get_sha256(abs_path),
				"size": f.get_length(),
				"role": rel_path.get_file().get_basename().get_slice("_", 0),
				}
			_by_path[rel_path] = entry
			_by_id[entry["id"]] = rel_path
	print("[assets] %d asset(s) indexé(s)" % _by_path.size())

static func path_for_id(id: String) -> String:
	return _by_id.get(id, "")

static func entry_for_path(rel_path: String) -> Dictionary:
	return _by_path.get(rel_path, {})
