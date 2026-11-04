extends RefCounted

const Defs = preload("res://shared/defs.gd")


static func can_move(snap: Dictionary, from: Vector2i, dir: Vector2i) -> bool:
	var target := from + dir
	var tiles: PackedByteArray = snap["tiles"]
	var width: int = snap["width"]
	var height := tiles.size() / width
	
	if target.x < 0 or target.y < 0 or target.x > width or target.y > height:
		return Defs.WALL
	
	
	# TODO 1 : retrouve la case visée dans snap["tiles"].
	#          La carte est rangée ligne par ligne : index = y * largeur + x.
	#          La largeur est dans snap["width"]. Pense aux bords de la carte :
	#          une case hors carte compte comme un mur.
	# TODO 2 : si c'est un mur, renvoie false.
	# TODO 3 : si un ennemi est sur la case (snap["enemies"] est une liste
	#          de positions), renvoie false : le serveur fera une attaque, pas un pas.
	return true