extends Node
## Autoload « Cartes » : charge les paquets de cartes (fichiers JSON).
## - res://data/paquets/*.json : paquets livrés avec le jeu
## - user://paquets/*.json     : paquets créés dans l'éditeur
## En ligne, l'hôte enverra ses paquets aux autres joueurs (voir exporter/importer).

signal paquets_modifies

const DOSSIER_JEU := "res://data/paquets"
const DOSSIER_UTILISATEUR := "user://paquets"

## Chaque paquet : {"nom": String, "chemin": String, "actif": bool, "cartes": Array}
var paquets: Array = []

## Paramètres de la prochaine partie, remplis par le menu.
var config_partie: Dictionary = {}

const SAUVEGARDE := "user://partie.sav"


func _ready() -> void:
	recharger()


func recharger() -> void:
	paquets.clear()
	DirAccess.make_dir_recursive_absolute(DOSSIER_UTILISATEUR)
	for dossier in [DOSSIER_JEU, DOSSIER_UTILISATEUR]:
		for f in _lister_json(dossier):
			var p := _lire(dossier.path_join(f))
			if not p.is_empty():
				paquets.append(p)
	paquets_modifies.emit()


func _lister_json(dossier: String) -> Array[String]:
	var res: Array[String] = []
	var d := DirAccess.open(dossier)
	if d == null:
		return res
	for f in d.get_files():
		if f.ends_with(".json"):
			res.append(f)
	res.sort()
	return res


func _lire(chemin: String) -> Dictionary:
	var txt := FileAccess.get_file_as_string(chemin)
	var donnees = JSON.parse_string(txt)
	if typeof(donnees) != TYPE_DICTIONARY:
		push_warning("Paquet illisible : %s" % chemin)
		return {}
	return {
		"nom": str(donnees.get("paquet", chemin.get_file().get_basename())),
		"chemin": chemin,
		"actif": donnees.get("actif", true),
		"cartes": entiers(donnees.get("cartes", [])),
	}


## Le JSON lit tous les nombres comme des décimaux : on remet les entiers en entiers.
static func entiers(v):
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if v == floorf(v) else v
		TYPE_ARRAY:
			return v.map(func(x): return entiers(x))
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[k] = entiers(v[k])
			return d
	return v


## Toutes les cartes des paquets actifs, indexées par id.
func toutes() -> Dictionary:
	var res := {}
	for p in paquets:
		if p.actif:
			for c in p.cartes:
				res[str(c.get("id", ""))] = c
	return res


func carte(id: String) -> Dictionary:
	for p in paquets:
		for c in p.cartes:
			if str(c.get("id", "")) == id:
				return c
	return {}


## Enregistre un paquet. Un paquet du jeu est réécrit dans res:// si possible
## (lancement depuis l'éditeur Godot), sinon copié dans user://.
func enregistrer(p: Dictionary) -> String:
	var contenu := {"paquet": p.nom, "version": 1, "actif": p.actif, "cartes": p.cartes}
	var texte := JSON.stringify(contenu, "  ", false)
	var f := FileAccess.open(p.chemin, FileAccess.WRITE)
	if f == null:
		p.chemin = DOSSIER_UTILISATEUR.path_join(p.chemin.get_file())
		f = FileAccess.open(p.chemin, FileAccess.WRITE)
	if f == null:
		return "Impossible d'écrire %s" % p.chemin
	f.store_string(texte)
	f.close()
	paquets_modifies.emit()
	return ""


func nouveau_paquet(nom: String) -> Dictionary:
	var fichier := nom.to_lower().replace(" ", "_").validate_filename() + ".json"
	var p := {"nom": nom, "chemin": DOSSIER_UTILISATEUR.path_join(fichier), "actif": true, "cartes": []}
	paquets.append(p)
	enregistrer(p)
	return p


func id_libre(type: String) -> String:
	var prefixe := "A" if type == "animal" else "L"
	var n := 1
	var ids := {}
	for p in paquets:
		for c in p.cartes:
			ids[str(c.get("id", ""))] = true
	while ids.has("%s%04d" % [prefixe, n]):
		n += 1
	return "%s%04d" % [prefixe, n]


## Pour le jeu en ligne : l'hôte envoie ses cartes actives.
func exporter_actives() -> Array:
	return toutes().values()


func sauvegarder_partie(etat: Dictionary, cartes_partie: Dictionary, options: Dictionary) -> void:
	var f := FileAccess.open(SAUVEGARDE, FileAccess.WRITE)
	if f:
		f.store_string(var_to_str({"etat": etat, "cartes": cartes_partie, "options": options}))


func charger_partie() -> Dictionary:
	if not FileAccess.file_exists(SAUVEGARDE):
		return {}
	var v = str_to_var(FileAccess.get_file_as_string(SAUVEGARDE))
	return v if typeof(v) == TYPE_DICTIONARY else {}
