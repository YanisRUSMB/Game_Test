extends Node2D
## Affiche un snapshot. Ne dépend que de shared/.
## Chaque élément utilise sa texture streamée si elle est arrivée,
## sinon un carré de couleur (l'asset de repli).

const Defs = preload("res://shared/defs.gd")
const TILE := 16

var snap := {}
var cache = null   # le cache d'assets, ou null (mode local : on dessine les couleurs)


func render(snapshot: Dictionary) -> void:
	snap = snapshot
	queue_redraw()


## Une nouvelle texture est disponible : on redessine.
func on_texture_ready(_role: String) -> void:
	queue_redraw()


func _draw() -> void:
	if snap.is_empty():
		return
	# Les textures sont demandées UNE fois par dessin, pas pour chaque case.
	var tex_sol = _tex("sol")
	var tex_mur = _tex("mur")
	var tex_coffre = _tex("coffre")
	var tex_ennemi = _tex("ennemi")
	var tex_decor = _tex("decor")

	var w: int = snap["width"]
	var tiles: PackedByteArray = snap["tiles"]
	var h := tiles.size() / w

	# Le décor en fond, étiré sur toute la carte.
	if tex_decor != null:
		draw_texture_rect(tex_decor, Rect2(Vector2.ZERO, Vector2(w, h) * TILE), false)

	for i in tiles.size():
		var p := Vector2i(i % w, i / w)
		if tiles[i] == Defs.WALL:
			_cell(p, Color("22222a"), 0, tex_mur)
		else:
			_cell(p, Color("6b6b60"), 0, tex_sol)
	_cell(snap["stairs"], Color("f5d742"))
	for p in snap["chests"]:
		_cell(p, Color("e08a2e"), 3, tex_coffre)
	for p in snap["enemies"]:
		_cell(p, Color("e04848"), 2, tex_ennemi)
	_cell(snap["player_pos"], Color("8a8a8a") if snap["game_over"] else Color("4fc3f7"), 1)


## La texture d'un rôle, ou null (pas de cache, ou pas encore arrivée).
func _tex(role: String) -> Texture2D:
	return cache.texture_for_role(role) if cache != null else null


## Dessine une case : avec sa texture si elle est arrivée, sinon avec sa couleur.
func _cell(p: Vector2i, c: Color, inset: int = 0, tex: Texture2D = null) -> void:
	var rect := Rect2(Vector2(p) * TILE + Vector2(inset, inset), Vector2(TILE - 2 * inset, TILE - 2 * inset))
	if tex != null:
		draw_texture_rect(tex, rect, false)
	else:
		draw_rect(rect, c)
