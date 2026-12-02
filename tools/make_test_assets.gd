extends SceneTree
## OUTIL DE TEST — Fabrique des assets de test, rangés par étage.
## Le contenu n'a aucune importance : seules les TAILLES comptent,
## pour travailler sur le transport.
##
## Lancement (depuis le dossier du projet) :
##   godot --headless --path . -s res://tools/make_test_assets.gd
##
## Résultat : asset_store/ à la racine du projet, avec un fichier .gdignore
## pour que Godot n'importe pas ces images et ne les mette dans AUCUN export.

const STORE := "res://asset_store"

# nom -> côté de l'image en pixels.
# Le bruit aléatoire ne se compresse presque pas : le fichier PNG pèse
# environ côté x côté x 4 octets. 64 px ≈ 16 Ko, 512 px ≈ 1 Mo, 2048 px ≈ 16 Mo.
const SIZES := {"petit": 64, "moyen": 512, "gros": 2048}

# Ce que chaque étage utilise (la couleur sert juste à les reconnaître à l'œil).
const FLOORS := {
	"commun": [
		["sol", "petit", Color(0.42, 0.42, 0.38)],
		["mur", "petit", Color(0.13, 0.13, 0.16)],
		["coffre", "moyen", Color(0.88, 0.54, 0.18)],
		],
	"etage_1": [
		["ennemi_rat", "moyen", Color(0.6, 0.3, 0.3)],
		["decor_mousse", "gros", Color(0.2, 0.5, 0.2)],
		],
	"etage_2": [
		["ennemi_squelette", "moyen", Color(0.85, 0.85, 0.8)],
		["decor_os", "gros", Color(0.7, 0.7, 0.6)],
		],
	"etage_3": [
		["ennemi_demon", "moyen", Color(0.8, 0.1, 0.1)],
		["decor_lave", "gros", Color(0.9, 0.4, 0.0)],
		["boss_dragon", "gros", Color(0.3, 0.0, 0.4)],
		],
	}


func _init() -> void:
	var root := ProjectSettings.globalize_path(STORE)
	DirAccess.make_dir_recursive_absolute(root)
	# .gdignore : Godot ignore complètement ce dossier (ni import, ni export).
	FileAccess.open(root.path_join(".gdignore"), FileAccess.WRITE)

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026          # mêmes images à chaque lancement
	var total := 0
	for floor_name in FLOORS:
		var dir := root.path_join(floor_name)
		DirAccess.make_dir_recursive_absolute(dir)
		for entry in FLOORS[floor_name]:
			var path := dir.path_join("%s.png" % entry[0])
			_make_image(SIZES[entry[1]], entry[2], rng).save_png(path)
			var size := FileAccess.get_file_as_bytes(path).size()
			total += size
			print("%-30s %10s" % ["%s/%s.png" % [floor_name, entry[0]], _human(size)])
	print("Total : %s dans %s" % [_human(total), root])
	quit()


## Une couleur de base, plus du bruit pour empêcher la compression.
func _make_image(side: int, base: Color, rng: RandomNumberGenerator) -> Image:
	var data := PackedByteArray()
	data.resize(side * side * 4)
	for i in range(0, data.size(), 4):
		data[i] = clampi(int(base.r * 255) + rng.randi_range(-40, 40), 0, 255)
		data[i + 1] = clampi(int(base.g * 255) + rng.randi_range(-40, 40), 0, 255)
		data[i + 2] = clampi(int(base.b * 255) + rng.randi_range(-40, 40), 0, 255)
		data[i + 3] = rng.randi_range(0, 255)
	return Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, data)


func _human(bytes: int) -> String:
	if bytes >= 1048576:
		return "%.1f Mo" % (bytes / 1048576.0)
	return "%.1f Ko" % (bytes / 1024.0)