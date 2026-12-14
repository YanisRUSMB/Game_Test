extends Node

signal texture_ready(role: String)

var _textures := {}
var _role_to_id := {}
var _assets := {}
var _incoming := {}


## Reçoit un morceau d'asset.
func receive_chunk(id: String, offset: int, total: int, data: PackedByteArray) -> void:
	# Premier morceau (ou envoi recommencé) : tampon neuf.
	if offset == 0:
		_incoming[id] = {"total": total, "data": PackedByteArray()}
	# Morceau d'un asset qu'on n'attend pas (abandonné entre-temps) : on l'ignore.
	if not _incoming.has(id):
		return
	var entry: Dictionary = _incoming[id]
	# Le morceau doit continuer exactement le tampon, sinon l'asset est fichu.
	if offset != entry["data"].size():
		print("[assets] morceau inattendu pour %s… : abandon" % id.left(8))
		_incoming.erase(id)
		return
	entry["data"].append_array(data)
	if entry["data"].size() < entry["total"]:
		return    # pas encore complet
	# Complet : on vérifie l'empreinte avant de l'accepter.
	_incoming.erase(id)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(entry["data"])
	var encoded := ctx.finish().hex_encode()
	if encoded == id:
		_assets[id] = entry["data"]
		_make_texture(id)
		print("[assets] complet et vérifié : %s… (%d octets)" % [id.left(8), entry["data"].size()])
	else:
		print("[assets] refusé : empreinte incorrecte pour %s…" % id.left(8))
		
## Reçoit un manifeste et renvoie les identifiants qu'il faut demander.
func missing_from(manifest: Array) -> Array[String]:
	_role_to_id.clear()
	var missing: Array[String] = []
	for item in manifest:
		_role_to_id[item["role"]] = item["id"]
		if not _assets.has(item["id"]):
			missing.append(item["id"])
	return missing


func texture_for_role(role: String) -> Texture2D:
	var id : String = _role_to_id.get(role, "")
	if id == "":
		return null
	return _textures.get(id)

func _make_texture(id: String) -> void:
	var image := Image.new()
	if image.load_png_from_buffer(_assets[id]) != OK:
		print("[assets] %s… n'est pas un PNG valide" % id.left(8))
		return
	_textures[id] = ImageTexture.create_from_image(image)
	var role = _role_to_id.find_key(id)
	if role != null:
		texture_ready.emit(role)