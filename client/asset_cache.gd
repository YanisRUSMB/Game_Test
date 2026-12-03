extends Node

var _assets := {}

## Reçoit un manifeste et renvoie les identifiants qu'il faut demander.
func missing_from(manifest: Array) -> Array[String]:
	var missing: Array[String] = []
	for item in manifest:
		if not _assets.has(item["id"]):
			missing.append(item["id"])
	return missing