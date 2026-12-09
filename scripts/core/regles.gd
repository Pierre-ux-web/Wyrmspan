class_name Regles
## Constantes du jeu et catalogue des effets de cartes.
## Ajouter une entrée dans ACTIONS_EFFETS ou CONDITIONS la rend disponible
## dans l'éditeur de cartes ; il reste à l'implémenter dans moteur.gd.

const NOURRITURES := ["viande", "lait", "baies", "herbe"]
const RESSOURCES := ["viande", "lait", "baies", "herbe", "cristal"]
const BIOMES := ["sous_bois", "riviere", "falaise"]
const TAILLES := ["bebe", "petit", "moyen", "grand"]
## Un Lieu de vie accueille au moins les Petits (et donc les Bébés).
const CAPACITES := ["petit", "moyen", "grand"]
## Un Bébé déclenche sa capacité spéciale à la 3e activation de ses effets.
const DECLENCHEMENTS_SPECIALE := 3

const NOMS := {
	"viande": "Viande", "lait": "Lait", "baies": "Baies", "herbe": "Herbe", "cristal": "Cristal",
	"sous_bois": "Sous-bois", "riviere": "Rivière", "falaise": "Falaise",
	"bebe": "Bébé", "petit": "Petit", "moyen": "Moyen", "grand": "Grand",
	"animal": "Animal", "lieu": "Lieu de vie",
	"fourrager": "Fourrager", "amenager": "Aménager", "accueillir": "Accueillir",
	"parcourir": "Parcourir", "recruter": "Recruter", "passer": "Passer",
	"gauche": "gauche", "droite": "droite", "premiere": "première", "derniere": "dernière",
	"animal_tag": "Animal avec le tag", "animal_biome": "Animal dans le biome",
	"lieu_biome": "Lieu de vie dans le biome", "animal_taille": "Animal de taille", "oeufs": "Œuf",
}

const EMPLACEMENTS := 4
const NB_SAISONS := 4
const AVENTURIERS_PAR_SAISON := [4, 5, 5, 6]
const POINTS_OBJECTIFS := [[5, 3, 1], [6, 4, 2], [7, 5, 3], [8, 6, 4]]
const LIMITE_MAIN := 8
const TAILLE_GARDE_MANGER := 5
const TAILLE_MARCHE := 3
const POINTS_HARMONIE := 4
const ACTIONS := ["fourrager", "amenager", "accueillir", "parcourir", "recruter"]

## Gain de base quand on parcourt un biome (+1 par Animal présent).
const GAIN_BIOME := {
	"sous_bois": {"type": "prendre_garde_manger", "base": 1, "texte": "1 nourriture du garde-manger"},
	"riviere": {"type": "gagner_pieces", "base": 2, "texte": "2 pièces"},
	"falaise": {"type": "piocher", "base": 1, "texte": "1 carte"},
}

const DECLENCHEURS := {
	"a_l_arrivee": "À l'arrivée",
	"en_parcourant": "En parcourant",
	"fin_de_saison": "Fin de saison",
	"fin_de_partie": "Fin de partie",
	"quand_adversaire_accueille": "Quand un adversaire accueille",
	"quand_je_fourrage": "Quand je fourrage",
}

## Types de paramètres : entier, ressource, nourriture, biome, taille, tag, texte, direction, position, quoi.
const ACTIONS_EFFETS := {
	"gagner": {"libelle": "Gagner une ressource", "params": {"ressource": "ressource", "quantite": "entier"},
		"texte": "gagnez {quantite} {ressource}"},
	"payer": {"libelle": "Payer une ressource", "params": {"ressource": "ressource", "quantite": "entier"},
		"texte": "payez {quantite} {ressource}"},
	"gagner_pieces": {"libelle": "Gagner des pièces", "params": {"quantite": "entier"},
		"texte": "gagnez {quantite} pièce(s)"},
	"piocher": {"libelle": "Piocher des cartes", "params": {"quantite": "entier"},
		"texte": "piochez {quantite} carte(s)"},
	"defausser": {"libelle": "Défausser des cartes", "params": {"quantite": "entier"},
		"texte": "défaussez {quantite} carte(s)"},
	"pondre": {"libelle": "Pondre sur ce lieu", "params": {"quantite": "entier"},
		"texte": "pondez {quantite} œuf(s) ici"},
	"prendre_garde_manger": {"libelle": "Prendre au garde-manger", "params": {"quantite": "entier"},
		"texte": "prenez {quantite} ressource(s) au garde-manger"},
	"gagner_aventurier": {"libelle": "Gagner un Aventurier", "params": {"quantite": "entier"},
		"texte": "gagnez {quantite} Aventurier(s) (aussi pour les saisons suivantes)"},
	"activer_voisin": {"libelle": "Activer le voisin", "params": {"direction": "direction"},
		"texte": "activez l'Animal à {direction}"},
	"donner_a_tous": {"libelle": "Tous les joueurs gagnent", "params": {"ressource": "ressource", "quantite": "entier"},
		"texte": "chaque joueur gagne {quantite} {ressource}"},
	"points_par": {"libelle": "Points par…", "params": {"quoi": "quoi", "tag": "tag", "biome": "biome", "taille": "taille", "points": "entier"},
		"texte": "{points} point(s) par {quoi}"},
}

const CONDITIONS := {
	"possede": {"libelle": "Possède une ressource", "params": {"ressource": "ressource", "min": "entier"},
		"texte": "si vous avez au moins {min} {ressource}"},
	"nb_animaux_biome": {"libelle": "Animaux dans un biome", "params": {"biome": "biome", "min": "entier"},
		"texte": "si vous avez au moins {min} Animaux en {biome}"},
	"a_tag_dans_territoire": {"libelle": "Tag dans le territoire", "params": {"tag": "tag", "min": "entier"},
		"texte": "si vous avez au moins {min} Animaux {tag}"},
	"position": {"libelle": "Position dans le biome", "params": {"valeur": "position"},
		"texte": "si c'est le {valeur} Animal du biome"},
}

const CHOIX_PARAMS := {
	"ressource": RESSOURCES,
	"nourriture": NOURRITURES,
	"biome": BIOMES,
	"taille": TAILLES,
	"direction": ["gauche", "droite"],
	"position": ["premiere", "derniere"],
	"quoi": ["animal_tag", "animal_biome", "lieu_biome", "animal_taille", "oeufs"],
}

## Objectifs de saison : la mesure la plus haute gagne.
const OBJECTIFS := [
	{"id": "O1", "nom": "Le plus d'Animaux en Sous-bois", "mesure": "animaux_biome", "biome": "sous_bois"},
	{"id": "O2", "nom": "Le plus d'Animaux en Rivière", "mesure": "animaux_biome", "biome": "riviere"},
	{"id": "O3", "nom": "Le plus d'Animaux en Falaise", "mesure": "animaux_biome", "biome": "falaise"},
	{"id": "O4", "nom": "Le plus d'Œufs", "mesure": "oeufs"},
	{"id": "O5", "nom": "Le plus de Lieux de vie", "mesure": "lieux"},
	{"id": "O6", "nom": "Le plus d'Animaux nocturnes", "mesure": "tag", "tag": "nocturne"},
	{"id": "O7", "nom": "Le plus d'Animaux volants", "mesure": "tag", "tag": "volant"},
	{"id": "O8", "nom": "Le plus de cartes en main", "mesure": "main"},
]

## Vœux : objectif secret de fin de partie (mêmes actions que points_par).
const VOEUX := [
	{"id": "V1", "nom": "Ami des eaux", "actions": [{"type": "points_par", "quoi": "animal_tag", "tag": "aquatique", "points": 2}]},
	{"id": "V2", "nom": "Veilleur de nuit", "actions": [{"type": "points_par", "quoi": "animal_tag", "tag": "nocturne", "points": 2}]},
	{"id": "V3", "nom": "Maître des cimes", "actions": [{"type": "points_par", "quoi": "animal_biome", "biome": "falaise", "points": 2}]},
	{"id": "V4", "nom": "Gardien des bois", "actions": [{"type": "points_par", "quoi": "animal_biome", "biome": "sous_bois", "points": 2}]},
	{"id": "V5", "nom": "Couveur", "actions": [{"type": "points_par", "quoi": "oeufs", "points": 1}]},
	{"id": "V6", "nom": "Petit peuple", "actions": [{"type": "points_par", "quoi": "animal_taille", "taille": "petit", "points": 2}]},
]


static func nom(cle) -> String:
	return NOMS.get(str(cle), str(cle))


static func taille_index(t) -> int:
	return TAILLES.find(str(t))


static func objectif(id: String) -> Dictionary:
	for o in OBJECTIFS:
		if o.id == id:
			return o
	return {}


static func voeu(id: String) -> Dictionary:
	for v in VOEUX:
		if v.id == id:
			return v
	return {}


## Remplace {param} par la valeur lisible.
static func formater(modele: String, params: Dictionary) -> String:
	var t := modele
	for k in params:
		var v = params[k]
		var lisible := nom(v)
		if k == "quoi":
			match str(v):
				"animal_tag": lisible = "Animal %s" % str(params.get("tag", "?"))
				"animal_biome": lisible = "Animal en %s" % nom(params.get("biome", "?"))
				"lieu_biome": lisible = "Lieu de vie en %s" % nom(params.get("biome", "?"))
				"animal_taille": lisible = "Animal %s" % nom(params.get("taille", "?")).to_lower()
				"oeufs": lisible = "Œuf"
		t = t.replace("{%s}" % k, lisible)
	return t


static func decrire_action(a: Dictionary) -> String:
	var def = ACTIONS_EFFETS.get(a.get("type", ""), null)
	if def == null:
		return "[action inconnue : %s]" % a.get("type", "")
	return formater(def.texte, a)


static func decrire_condition(c: Dictionary) -> String:
	var def = CONDITIONS.get(c.get("type", ""), null)
	if def == null:
		return ""
	return formater(def.texte, c)


## Texte de la capacité spéciale d'un Bébé.
static func decrire_speciale(c: Dictionary) -> String:
	var morceaux: Array[String] = []
	for a in c.get("speciale", {}).get("actions", []):
		morceaux.append(decrire_action(a))
	if morceaux.is_empty():
		return ""
	return "3e déclenchement : %s (une seule fois)." % ", puis ".join(morceaux)


static func decrire_effet(e: Dictionary) -> String:
	var morceaux: Array[String] = []
	for a in e.get("actions", []):
		morceaux.append(decrire_action(a))
	var t := ", puis ".join(morceaux)
	if e.has("condition") and not e.condition.is_empty():
		t = decrire_condition(e.condition) + ", " + t
	if e.get("optionnel", false):
		t = "vous pouvez : " + t
	return "%s : %s." % [DECLENCHEURS.get(e.get("declencheur", ""), "?"), t]
