extends RefCounted
## GÉNÉRIQUE — Sauvegardes des joueurs sur le disque du serveur.
## Un fichier par jeton : user://saves/<jeton>.save
## Ce module ne sait pas CE QU'IL Y A dans une sauvegarde : il range et relit
## un dictionnaire. Le contenu est décidé par logic/save_data.gd.

const DIR := "user://saves"


static func _path(token: String) -> String:
	return "%s/%s.save" % [DIR, token]


static func save(token: String, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(_path(token), FileAccess.WRITE)
	if f == null:
		printerr("[sauvegarde] impossible d'écrire %s" % _path(token))
		return
	f.store_var(data)          # garde les types Godot (Vector2i, Dictionary…)


## Renvoie la sauvegarde, ou un dictionnaire vide s'il n'y en a pas.
static func load_data(token: String) -> Dictionary:
	var path := _path(token)
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var data = f.get_var()     # get_var refuse les objets par défaut : pas de code caché
	return data if typeof(data) == TYPE_DICTIONARY else {}


static func delete(token: String) -> void:
	if FileAccess.file_exists(_path(token)):
		DirAccess.remove_absolute(_path(token))


## Supprime les sauvegardes non modifiées depuis plus de max_age_s secondes.
## Renvoie le nombre de fichiers supprimés.
static func cleanup(max_age_s: float) -> int:
	var dir := DirAccess.open(DIR)
	if dir == null:
		return 0                 # pas encore de dossier : rien à nettoyer
	var now := Time.get_unix_time_from_system()
	var removed := 0
	for file_name in dir.get_files():
		if not file_name.ends_with(".save"):
			continue
		var path := "%s/%s" % [DIR, file_name]
		if now - FileAccess.get_modified_time(path) > max_age_s:
			DirAccess.remove_absolute(path)
			removed += 1
	return removed
