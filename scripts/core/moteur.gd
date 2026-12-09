class_name Moteur
extends RefCounted
## Logique du jeu, sans aucun affichage.
## L'état est un simple Dictionary (sérialisable en JSON : sauvegarde et réseau).
## Toute modification passe par jouer(action), qui renvoie "" ou un message d'erreur.
##
## Actions possibles (toutes avec "joueur": index) :
##   {"type":"fourrager", "indices":[i, j]}
##   {"type":"amenager", "carte":id, "biome":b}
##   {"type":"accueillir", "carte":id, "biome":b, "index":i}
##   {"type":"parcourir", "biome":b}
##   {"type":"recruter", "carte":id}  ou  {"type":"recruter", "pioche":"animal"|"lieu"}
##   {"type":"passer"}
##   {"type":"repondre", "valeur":v}   (réponse au choix en attente)

signal etat_change

var etat: Dictionary = {}
var cartes: Dictionary = {}  # id -> carte
var rng := RandomNumberGenerator.new()


# ---------------------------------------------------------------- Mise en place

func nouvelle_partie(noms: Array, base_cartes: Dictionary, graine: int = -1) -> void:
	cartes = base_cartes
	if graine < 0:
		rng.randomize()
	else:
		rng.seed = graine
	var animaux: Array = []
	var lieux: Array = []
	for id in cartes:
		var n := maxi(1, int(cartes[id].get("exemplaires", 1)))
		for k in n:
			var exemplaire: String = id if k == 0 else "%s#%d" % [id, k + 1]
			if cartes[id].get("type") == "animal":
				animaux.append(exemplaire)
			else:
				lieux.append(exemplaire)
	animaux.sort()
	lieux.sort()
	_melanger(animaux)
	_melanger(lieux)
	var objectifs: Array = []
	for o in Regles.OBJECTIFS:
		objectifs.append(o.id)
	_melanger(objectifs)
	var voeux: Array = []
	for v in Regles.VOEUX:
		voeux.append(v.id)
	_melanger(voeux)

	etat = {
		"saison": 0,
		"phase": "tour",
		"premier_joueur": 0,
		"joueur_actif": 0,
		"joueurs": [],
		"pioche": {"animal": animaux, "lieu": lieux},
		"defausse": [],
		"marche": {"animal": [], "lieu": []},
		"garde_manger": [],
		"cases_prises": {},
		"objectifs": objectifs.slice(0, Regles.NB_SAISONS),
		"file": [],
		"choix": {},
		"journal": [],
	}
	for i in noms.size():
		var territoire := {}
		for b in Regles.BIOMES:
			territoire[b] = []
		var j := {
			"nom": str(noms[i]),
			"pieces": 3,
			"ressources": {"viande": 1, "lait": 1, "baies": 1, "herbe": 1, "cristal": 0},
			"main": [],
			"aventuriers": 0,
			"bonus_aventuriers": 0,
			"territoire": territoire,
			"points_objectifs": 0,
			"points_effets": 0,
			"voeu": voeux[i % voeux.size()],
		}
		etat.joueurs.append(j)
		for k in 3:
			_piocher_type(i, "animal")
		for k in 2:
			_piocher_type(i, "lieu")
	_debut_saison()
	_log("La partie commence. Objectif de la saison 1 : %s." % Regles.objectif(etat.objectifs[0]).nom)
	_rng_sauver()


func charger(sauvegarde: Dictionary, base_cartes: Dictionary) -> void:
	cartes = base_cartes
	etat = sauvegarde
	rng.state = int(etat.get("rng_state", 0))


func _debut_saison() -> void:
	var s: int = etat.saison
	etat.cases_prises = {}
	for a in Regles.ACTIONS:
		etat.cases_prises[a] = 0
	for j in etat.joueurs:
		j.aventuriers = Regles.AVENTURIERS_PAR_SAISON[s] + j.bonus_aventuriers
	for t in ["animal", "lieu"]:
		etat.defausse.append_array(etat.marche[t])
		etat.marche[t] = []
	_remplir_marche()
	etat.garde_manger = []
	_remplir_garde_manger()
	etat.joueur_actif = etat.premier_joueur
	etat.phase = "tour"


# ---------------------------------------------------------------- Accès

func joueur(i: int) -> Dictionary:
	return etat.joueurs[i]


## Accepte aussi les exemplaires multiples (« L0001#2 »).
func carte(id) -> Dictionary:
	return cartes.get(str(id).get_slice("#", 0), {})


## Index du joueur qui doit agir (celui du choix en attente, sinon le joueur actif).
func joueur_attendu() -> int:
	if not etat.choix.is_empty():
		return etat.choix.joueur
	return etat.joueur_actif


func est_finie() -> bool:
	return etat.phase == "fini"


func cout_case(action: String) -> int:
	return 1 if etat.cases_prises.get(action, 0) > 0 else 0


# ---------------------------------------------------------------- Point d'entrée

func jouer(action: Dictionary) -> String:
	if est_finie():
		return "La partie est terminée."
	var ji: int = int(action.get("joueur", joueur_attendu()))
	if ji != joueur_attendu():
		return "Ce n'est pas à %s de jouer." % joueur(ji).nom
	var err := ""
	if action.type == "repondre":
		err = _repondre(action.get("valeur"))
	elif not etat.choix.is_empty():
		err = "Un choix est en attente."
	else:
		err = _action_principale(ji, action)
	if err != "":
		return err
	_avancer()
	_rng_sauver()
	etat_change.emit()
	return ""


func _action_principale(ji: int, a: Dictionary) -> String:
	var j := joueur(ji)
	if j.aventuriers <= 0:
		return "Plus d'Aventurier disponible."
	var t: String = a.type
	if t == "passer":
		j.aventuriers -= 1
		j.pieces += 1
		_log("%s passe et gagne 1 pièce." % j.nom)
		etat.fin_tour_en_attente = true
		return ""
	if not t in Regles.ACTIONS:
		return "Action inconnue."
	var cout := cout_case(t)
	var err := ""
	match t:
		"fourrager": err = _verifier_fourrager(j, a, cout)
		"amenager": err = _verifier_amenager(j, a, cout)
		"accueillir": err = _verifier_accueillir(j, a, cout)
		"parcourir": err = "" if a.get("biome") in Regles.BIOMES else "Biome inconnu."
		"recruter": err = _verifier_recruter(a)
	if err == "" and j.pieces < cout:
		err = "Il faut 1 pièce : cette action a déjà été prise."
	if err != "":
		return err
	j.pieces -= cout
	j.aventuriers -= 1
	etat.cases_prises[t] += 1
	match t:
		"fourrager": _faire_fourrager(ji, a)
		"amenager": _faire_amenager(ji, a)
		"accueillir": _faire_accueillir(ji, a)
		"parcourir": _faire_parcourir(ji, a.biome)
		"recruter": _faire_recruter(ji, a)
	etat.fin_tour_en_attente = true
	return ""


# ---------------------------------------------------------------- Actions

func _verifier_fourrager(_j: Dictionary, a: Dictionary, _cout: int) -> String:
	var ind: Array = a.get("indices", [])
	var n := mini(2, etat.garde_manger.size())
	if ind.size() != n:
		return "Choisissez %d ressource(s) du garde-manger." % n
	var vus := {}
	for i in ind:
		if int(i) < 0 or int(i) >= etat.garde_manger.size() or vus.has(int(i)):
			return "Choix de ressources invalide."
		vus[int(i)] = true
	return ""


func _faire_fourrager(ji: int, a: Dictionary) -> void:
	var ind: Array = []
	for i in a.indices:
		ind.append(int(i))
	ind.sort()
	ind.reverse()
	var pris: Array[String] = []
	for i in ind:
		var r: String = etat.garde_manger[i]
		joueur(ji).ressources[r] += 1
		pris.append(Regles.nom(r))
		etat.garde_manger.remove_at(i)
	_log("%s fourrage : %s." % [joueur(ji).nom, ", ".join(pris)])
	_declencher_chez(ji, "quand_je_fourrage")


func _verifier_amenager(j: Dictionary, a: Dictionary, cout: int) -> String:
	var id := str(a.get("carte", ""))
	var c := carte(id)
	if not id in j.main or c.get("type") != "lieu":
		return "Ce Lieu de vie n'est pas dans votre main."
	var b := str(a.get("biome", ""))
	if not b in c.get("biomes", []):
		return "Ce Lieu de vie ne va pas en %s." % Regles.nom(b)
	if j.territoire[b].size() >= Regles.EMPLACEMENTS:
		return "Ce biome est complet."
	if j.pieces < int(c.get("cout_pieces", 0)) + cout:
		return "Pas assez de pièces."
	return ""


func _faire_amenager(ji: int, a: Dictionary) -> void:
	var j := joueur(ji)
	var c := carte(a.carte)
	j.pieces -= int(c.get("cout_pieces", 0))
	j.main.erase(a.carte)
	j.territoire[a.biome].append({"lieu": a.carte, "animal": "", "oeufs": 0})
	var idx: int = j.territoire[a.biome].size() - 1
	_log("%s aménage %s en %s." % [j.nom, c.nom, Regles.nom(a.biome)])
	var bonus: Array = c.get("bonus_pose", [])
	if not bonus.is_empty():
		_empiler(ji, a.carte, a.biome, idx, {"declencheur": "a_l_arrivee", "actions": bonus})
	for e in c.get("effets", []):
		if e.get("declencheur") == "a_l_arrivee":
			_empiler(ji, a.carte, a.biome, idx, e)


func _verifier_accueillir(j: Dictionary, a: Dictionary, cout: int) -> String:
	var id := str(a.get("carte", ""))
	var c := carte(id)
	if not id in j.main or c.get("type") != "animal":
		return "Cet Animal n'est pas dans votre main."
	var b := str(a.get("biome", ""))
	if not b in c.get("biomes", []):
		return "Cet Animal ne vit pas en %s." % Regles.nom(b)
	var i := int(a.get("index", -1))
	if not b in j.territoire or i < 0 or i >= j.territoire[b].size():
		return "Il faut un Lieu de vie à cet endroit."
	var place: Dictionary = j.territoire[b][i]
	if place.animal != "":
		return "Ce Lieu de vie est déjà occupé."
	var lieu := carte(place.lieu)
	if Regles.taille_index(c.get("taille")) > Regles.taille_index(lieu.get("capacite")):
		return "Ce Lieu de vie est trop petit."
	if j.pieces < cout:
		return "Il faut 1 pièce : cette action a déjà été prise."
	if not peut_payer(j, c.get("cout", {})):
		return "Pas assez de nourriture."
	return ""


func _faire_accueillir(ji: int, a: Dictionary) -> void:
	var j := joueur(ji)
	var c := carte(a.carte)
	payer(j, c.get("cout", {}))
	j.main.erase(a.carte)
	j.territoire[a.biome][int(a.index)].animal = a.carte
	j.territoire[a.biome][int(a.index)].declenchements = 0
	_log("%s accueille %s en %s." % [j.nom, c.nom, Regles.nom(a.biome)])
	for e in c.get("effets", []):
		if e.get("declencheur") == "a_l_arrivee":
			_empiler(ji, a.carte, a.biome, int(a.index), e)
	for k in etat.joueurs.size():
		if k != ji:
			_declencher_chez(k, "quand_adversaire_accueille")


func _faire_parcourir(ji: int, b: String) -> void:
	var j := joueur(ji)
	var places: Array = j.territoire[b]
	var n := 0
	for p in places:
		if p.animal != "":
			n += 1
	var g: Dictionary = Regles.GAIN_BIOME[b]
	_log("%s parcourt %s." % [j.nom, Regles.nom(b)])
	_empiler(ji, "", b, -1, {"declencheur": "en_parcourant", "actions": [{"type": g.type, "quantite": g.base + n}]})
	for i in range(places.size() - 1, -1, -1):
		_empiler_place(ji, b, i, "en_parcourant")


func _verifier_recruter(a: Dictionary) -> String:
	if a.has("carte"):
		for t in ["animal", "lieu"]:
			if str(a.carte) in etat.marche[t]:
				return ""
		return "Cette carte n'est pas au marché."
	var t := str(a.get("pioche", ""))
	if not t in ["animal", "lieu"]:
		return "Pioche inconnue."
	if etat.pioche[t].is_empty() and not _defausse_contient(t):
		return "Cette pioche est vide."
	return ""


func _faire_recruter(ji: int, a: Dictionary) -> void:
	var j := joueur(ji)
	if a.has("carte"):
		var id := str(a.carte)
		for t in ["animal", "lieu"]:
			if id in etat.marche[t]:
				etat.marche[t].erase(id)
		j.main.append(id)
		_remplir_marche()
		_log("%s recrute %s au marché." % [j.nom, carte(id).get("nom", id)])
	else:
		for k in 2:
			_piocher_type(ji, a.pioche)
		_log("%s pioche 2 cartes %s." % [j.nom, "Animal" if a.pioche == "animal" else "Lieu de vie"])


# ---------------------------------------------------------------- Effets

func _empiler_place(ji: int, b: String, i: int, declencheur: String, en_tete := false) -> void:
	var p: Dictionary = joueur(ji).territoire[b][i]
	var pile: Array = []
	for id in [p.animal, p.lieu]:
		if id == "":
			continue
		for e in carte(id).get("effets", []):
			if e.get("declencheur") == declencheur:
				pile.append([id, e])
	if en_tete:
		pile.reverse()
	for x in pile:
		_empiler(ji, x[0], b, i, x[1], en_tete)


func _declencher_chez(ji: int, declencheur: String) -> void:
	for b in Regles.BIOMES:
		for i in joueur(ji).territoire[b].size():
			_empiler_place(ji, b, i, declencheur)


func _empiler(ji: int, id: String, b: String, i: int, effet: Dictionary, en_tete := false) -> void:
	var entree := {"joueur": ji, "carte": id, "biome": b, "index": i, "effet": effet,
		"etape": 0, "compte": 0, "accepte": false, "verifie": false}
	if en_tete:
		etat.file.insert(1 if etat.file.size() > 0 else 0, entree)
	else:
		etat.file.append(entree)


## Fait avancer la partie jusqu'au prochain choix ou au prochain tour.
func _avancer() -> void:
	while etat.choix.is_empty():
		if not etat.file.is_empty():
			_traiter_file()
			continue
		if etat.phase == "tour":
			if etat.get("fin_tour_en_attente", false):
				if _verifier_limite_main():
					return
				etat.fin_tour_en_attente = false
				_fin_tour()
				continue
			return
		if etat.phase == "fin_saison":
			_saison_suivante()
			continue
		return


func _traiter_file() -> void:
	var e: Dictionary = etat.file[0]
	var effet: Dictionary = e.effet
	var j := joueur(e.joueur)
	if not e.verifie:
		e.verifie = true
		if effet.has("condition") and not effet.condition.is_empty() and not condition_vraie(e, effet.condition):
			etat.file.pop_front()
			return
		if effet.get("optionnel", false):
			if not _effet_faisable(j, effet):
				etat.file.pop_front()
				return
			_demander(e.joueur, "oui_non", "%s — %s Le faire ?" % [carte(e.carte).get("nom", ""), Regles.decrire_effet(effet)],
				[{"valeur": true, "libelle": "Oui"}, {"valeur": false, "libelle": "Non"}])
			return
	if not e.get("compte_fait", false):
		e.compte_fait = true
		_compter_declenchement(e)
	var actions: Array = effet.get("actions", [])
	if e.etape >= actions.size():
		etat.file.pop_front()
		return
	var fini := _executer(e, actions[e.etape])
	if fini:
		e.etape += 1
		e.compte = 0


## Compte les activations d'un Bébé ; à la 3e, sa capacité spéciale s'empile juste après.
func _compter_declenchement(e: Dictionary) -> void:
	if e.get("speciale", false) or e.carte == "" or e.index < 0:
		return
	var place: Dictionary = joueur(e.joueur).territoire[e.biome][e.index]
	if place.animal != e.carte:
		return
	var c := carte(e.carte)
	if c.get("taille") != "bebe":
		return
	place.declenchements = int(place.get("declenchements", 0)) + 1
	var actions: Array = c.get("speciale", {}).get("actions", [])
	if place.declenchements == Regles.DECLENCHEMENTS_SPECIALE and not actions.is_empty():
		_log("%s déclenche sa capacité spéciale !" % c.get("nom", ""))
		_empiler(e.joueur, e.carte, e.biome, e.index, {"declencheur": "speciale", "actions": actions}, true)
		etat.file[1].speciale = true


func est_bebe(place: Dictionary) -> bool:
	return place.get("animal", "") != "" and carte(place.animal).get("taille") == "bebe"


func _effet_faisable(j: Dictionary, effet: Dictionary) -> bool:
	var a_payer := {}
	for a in effet.get("actions", []):
		if a.type == "payer":
			a_payer[a.ressource] = a_payer.get(a.ressource, 0) + int(a.quantite)
		if a.type == "defausser" and j.main.size() < int(a.quantite):
			return false
	return peut_payer(j, a_payer)


## Exécute une action d'effet. Renvoie false si elle attend un choix.
func _executer(e: Dictionary, a: Dictionary) -> bool:
	var ji: int = e.joueur
	var j := joueur(ji)
	var q := int(a.get("quantite", 1))
	match a.get("type", ""):
		"gagner":
			j.ressources[a.ressource] = j.ressources.get(a.ressource, 0) + q
		"payer":
			var cout := {a.ressource: q}
			if not peut_payer(j, cout):
				etat.file.pop_front()
				return false
			payer(j, cout)
		"gagner_pieces":
			j.pieces += q
		"gagner_aventurier":
			j.aventuriers += q
			j.bonus_aventuriers += q
		"donner_a_tous":
			for k in etat.joueurs:
				k.ressources[a.ressource] = k.ressources.get(a.ressource, 0) + q
		"pondre":
			if e.index >= 0 and not est_bebe(j.territoire[e.biome][e.index]):
				var place: Dictionary = j.territoire[e.biome][e.index]
				var maxi := int(carte(place.lieu).get("reserve_oeufs", 0))
				place.oeufs = mini(maxi, place.oeufs + q)
		"points_par":
			j.points_effets += _points_par(ji, a)
		"activer_voisin":
			if e.index >= 0:
				var v: int = e.index + (-1 if a.get("direction", "gauche") == "gauche" else 1)
				if v >= 0 and v < j.territoire[e.biome].size():
					_empiler_place(ji, e.biome, v, "en_parcourant", true)
		"piocher":
			if e.compte >= q:
				return true
			var dispo: Array = []
			for t in ["animal", "lieu"]:
				if not etat.pioche[t].is_empty() or _defausse_contient(t):
					dispo.append(t)
			if dispo.is_empty():
				return true
			if dispo.size() == 1:
				_piocher_type(ji, dispo[0])
				e.compte += 1
				return e.compte >= q
			_demander(ji, "pioche", "Piocher dans quelle pile ? (%d/%d)" % [e.compte + 1, q],
				[{"valeur": "animal", "libelle": "Animaux"}, {"valeur": "lieu", "libelle": "Lieux de vie"}])
			return false
		"defausser":
			if e.compte >= q or j.main.is_empty():
				return true
			_demander(ji, "defausser", "Défausser une carte (%d/%d)" % [e.compte + 1, q], _options_main(j))
			return false
		"prendre_garde_manger":
			if e.compte >= q or etat.garde_manger.is_empty():
				return true
			var opts: Array = []
			for i in etat.garde_manger.size():
				opts.append({"valeur": i, "libelle": Regles.nom(etat.garde_manger[i])})
			_demander(ji, "garde_manger", "Prendre au garde-manger (%d/%d)" % [e.compte + 1, q], opts)
			return false
		_:
			push_warning("Action d'effet non implémentée : %s" % a.get("type", ""))
	return true


func _repondre(v) -> String:
	var c: Dictionary = etat.choix
	if c.is_empty():
		return "Aucun choix en attente."
	var valide := false
	for o in c.options:
		if o.valeur == v or (typeof(o.valeur) != TYPE_BOOL and typeof(v) != TYPE_BOOL and str(o.valeur) == str(v)):
			valide = true
			v = o.valeur
	if not valide:
		return "Réponse invalide."
	var ji: int = c.joueur
	var j := joueur(ji)
	etat.choix = {}
	match c.type:
		"limite_main":
			j.main.erase(v)
			etat.defausse.append(v)
			return ""
	var e: Dictionary = etat.file[0]
	match c.type:
		"oui_non":
			if v:
				e.accepte = true
			else:
				etat.file.pop_front()
		"pioche":
			_piocher_type(ji, v)
			e.compte += 1
		"defausser":
			j.main.erase(v)
			etat.defausse.append(v)
			e.compte += 1
		"garde_manger":
			var r: String = etat.garde_manger[int(v)]
			j.ressources[r] += 1
			etat.garde_manger.remove_at(int(v))
			e.compte += 1
			_log("%s prend %s au garde-manger." % [j.nom, Regles.nom(r)])
	return ""


func _demander(ji: int, type: String, texte: String, options: Array) -> void:
	etat.choix = {"joueur": ji, "type": type, "texte": texte, "options": options}


func _options_main(j: Dictionary) -> Array:
	var opts: Array = []
	for id in j.main:
		opts.append({"valeur": id, "libelle": carte(id).get("nom", id)})
	return opts


func _verifier_limite_main() -> bool:
	var j := joueur(etat.joueur_actif)
	if j.main.size() > Regles.LIMITE_MAIN:
		_demander(etat.joueur_actif, "limite_main", "Main pleine : défaussez une carte (max %d)." % Regles.LIMITE_MAIN, _options_main(j))
		return true
	return false


# ---------------------------------------------------------------- Conditions et points

func condition_vraie(e: Dictionary, c: Dictionary) -> bool:
	var j := joueur(e.joueur)
	match c.get("type", ""):
		"possede":
			return j.ressources.get(c.ressource, 0) >= int(c.get("min", 1))
		"nb_animaux_biome":
			var b: String = c.get("biome", e.biome)
			return compter_animaux(j, func(_id, bb): return bb == b) >= int(c.get("min", 1))
		"a_tag_dans_territoire":
			var tag: String = c.get("tag", "")
			return compter_animaux(j, func(id, _bb): return tag in carte(id).get("tags", [])) >= int(c.get("min", 1))
		"position":
			if e.index < 0:
				return false
			var places: Array = j.territoire[e.biome]
			var occupes: Array = []
			for i in places.size():
				if places[i].animal != "":
					occupes.append(i)
			if occupes.is_empty():
				return false
			return e.index == (occupes[0] if c.get("valeur") == "premiere" else occupes[-1])
	return true


func compter_animaux(j: Dictionary, filtre: Callable) -> int:
	var n := 0
	for b in Regles.BIOMES:
		for p in j.territoire[b]:
			if p.animal != "" and filtre.call(p.animal, b):
				n += 1
	return n


func total_oeufs(j: Dictionary) -> int:
	var n := 0
	for b in Regles.BIOMES:
		for p in j.territoire[b]:
			n += int(p.oeufs)
	return n


func _points_par(ji: int, a: Dictionary) -> int:
	var j := joueur(ji)
	var pts := int(a.get("points", 1))
	match a.get("quoi", ""):
		"animal_tag":
			return pts * compter_animaux(j, func(id, _b): return a.get("tag", "") in carte(id).get("tags", []))
		"animal_biome":
			return pts * compter_animaux(j, func(_id, b): return b == a.get("biome", ""))
		"animal_taille":
			return pts * compter_animaux(j, func(id, _b): return carte(id).get("taille") == a.get("taille", ""))
		"lieu_biome":
			return pts * j.territoire.get(a.get("biome", ""), []).size()
		"oeufs":
			return pts * total_oeufs(j)
	return 0


func mesure_objectif(ji: int, o: Dictionary) -> int:
	var j := joueur(ji)
	match o.mesure:
		"animaux_biome": return compter_animaux(j, func(_id, b): return b == o.biome)
		"oeufs": return total_oeufs(j)
		"lieux":
			var n := 0
			for b in Regles.BIOMES:
				n += j.territoire[b].size()
			return n
		"tag": return compter_animaux(j, func(id, _b): return o.tag in carte(id).get("tags", []))
		"main": return j.main.size()
	return 0


## Détail du score d'un joueur (aussi utilisé en cours de partie pour l'affichage).
func score(ji: int) -> Dictionary:
	var j := joueur(ji)
	var s := {"cartes": 0, "oeufs": total_oeufs(j), "objectifs": j.points_objectifs, "harmonie": 0,
		"effets": j.points_effets, "voeu": 0, "ressources": 0}
	for b in Regles.BIOMES:
		var animaux := 0
		for p in j.territoire[b]:
			s.cartes += int(carte(p.lieu).get("points", 0))
			if p.animal != "":
				animaux += 1
				s.cartes += int(carte(p.animal).get("points", 0))
			for id in [p.lieu, p.animal]:
				if id == "":
					continue
				for e in carte(id).get("effets", []):
					if e.get("declencheur") == "fin_de_partie":
						for a in e.get("actions", []):
							if a.get("type") == "points_par":
								s.effets += _points_par(ji, a)
		if animaux >= Regles.EMPLACEMENTS:
			s.harmonie += Regles.POINTS_HARMONIE
	for a in Regles.voeu(j.voeu).get("actions", []):
		s.voeu += _points_par(ji, a)
	var stock := 0
	for r in Regles.RESSOURCES:
		stock += int(j.ressources.get(r, 0))
	s.ressources = stock / 4
	var total := 0
	for k in s:
		total += s[k]
	s.total = total
	return s


# ---------------------------------------------------------------- Tours et saisons

func _fin_tour() -> void:
	_remplir_garde_manger()
	var n: int = etat.joueurs.size()
	for k in range(1, n + 1):
		var i: int = (etat.joueur_actif + k) % n
		if joueur(i).aventuriers > 0:
			etat.joueur_actif = i
			return
	_fin_saison()


func _fin_saison() -> void:
	var s: int = etat.saison
	_log("— Fin de la saison %d —" % (s + 1))
	for j in etat.joueurs:
		for b in Regles.BIOMES:
			for p in j.territoire[b]:
				if p.animal != "" and not est_bebe(p):
					var l := carte(p.lieu)
					p.oeufs = mini(int(l.get("reserve_oeufs", 0)), p.oeufs + int(l.get("nid", 0)))
	var o := Regles.objectif(etat.objectifs[s])
	var valeurs: Array = []
	for i in etat.joueurs.size():
		valeurs.append(mesure_objectif(i, o))
	var distinctes: Array = []
	for v in valeurs:
		if v > 0 and not v in distinctes:
			distinctes.append(v)
	distinctes.sort()
	distinctes.reverse()
	var bareme: Array = Regles.POINTS_OBJECTIFS[mini(s, Regles.POINTS_OBJECTIFS.size() - 1)]
	for i in etat.joueurs.size():
		var rang := distinctes.find(valeurs[i])
		if rang >= 0 and rang < bareme.size():
			joueur(i).points_objectifs += bareme[rang]
			_log("%s marque %d points pour « %s »." % [joueur(i).nom, bareme[rang], o.nom])
	var n: int = etat.joueurs.size()
	for k in n:
		_declencher_chez((etat.premier_joueur + k) % n, "fin_de_saison")
	etat.phase = "fin_saison"


func _saison_suivante() -> void:
	etat.saison += 1
	if etat.saison >= Regles.NB_SAISONS:
		etat.phase = "fini"
		_log("Fin de la partie !")
		return
	etat.premier_joueur = (etat.premier_joueur + 1) % etat.joueurs.size()
	_debut_saison()
	_log("Saison %d. Objectif : %s." % [etat.saison + 1, Regles.objectif(etat.objectifs[etat.saison]).nom])


# ---------------------------------------------------------------- Ressources et cartes

func peut_payer(j: Dictionary, cout: Dictionary) -> bool:
	var cristal_requis := 0
	for r in cout:
		if r == "cristal":
			cristal_requis += int(cout[r])
		else:
			cristal_requis += maxi(0, int(cout[r]) - int(j.ressources.get(r, 0)))
	return int(j.ressources.get("cristal", 0)) >= cristal_requis


## Paye d'abord avec la bonne nourriture, puis complète avec du Cristal.
func payer(j: Dictionary, cout: Dictionary) -> void:
	for r in cout:
		var q := int(cout[r])
		if r == "cristal":
			j.ressources.cristal = int(j.ressources.cristal) - q
			continue
		var direct := mini(q, int(j.ressources.get(r, 0)))
		j.ressources[r] = int(j.ressources.get(r, 0)) - direct
		j.ressources.cristal = int(j.ressources.cristal) - (q - direct)


func _piocher_type(ji: int, t: String) -> void:
	if etat.pioche[t].is_empty():
		_recycler_defausse(t)
	if etat.pioche[t].is_empty():
		return
	joueur(ji).main.append(etat.pioche[t].pop_back())


func _defausse_contient(t: String) -> bool:
	for id in etat.defausse:
		if carte(id).get("type") == t:
			return true
	return false


func _recycler_defausse(t: String) -> void:
	var garde: Array = []
	for id in etat.defausse:
		if carte(id).get("type") == t:
			etat.pioche[t].append(id)
		else:
			garde.append(id)
	etat.defausse = garde
	_melanger(etat.pioche[t])


func _remplir_marche() -> void:
	for t in ["animal", "lieu"]:
		while etat.marche[t].size() < Regles.TAILLE_MARCHE:
			if etat.pioche[t].is_empty():
				_recycler_defausse(t)
			if etat.pioche[t].is_empty():
				break
			etat.marche[t].append(etat.pioche[t].pop_back())


func _remplir_garde_manger() -> void:
	var sac := ["viande", "viande", "lait", "lait", "baies", "baies", "herbe", "herbe", "cristal"]
	while etat.garde_manger.size() < Regles.TAILLE_GARDE_MANGER:
		etat.garde_manger.append(sac[rng.randi_range(0, sac.size() - 1)])


func _melanger(t: Array) -> void:
	for i in range(t.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var x = t[i]
		t[i] = t[k]
		t[k] = x


func _rng_sauver() -> void:
	etat.rng_state = rng.state


func _log(t: String) -> void:
	etat.journal.append(t)
	if etat.journal.size() > 200:
		etat.journal.pop_front()


# ---------------------------------------------------------------- Pour l'interface et les tests

## Liste de toutes les actions légales du joueur attendu.
func actions_legales() -> Array:
	var res: Array = []
	if est_finie():
		return res
	var ji := joueur_attendu()
	if not etat.choix.is_empty():
		for o in etat.choix.options:
			res.append({"type": "repondre", "joueur": ji, "valeur": o.valeur})
		return res
	var j := joueur(ji)
	if j.aventuriers <= 0:
		return res
	res.append({"type": "passer", "joueur": ji})
	var essais: Array = []
	var gm: int = etat.garde_manger.size()
	if gm >= 2:
		for a in gm:
			for b in range(a + 1, gm):
				essais.append({"type": "fourrager", "indices": [a, b]})
	elif gm == 1:
		essais.append({"type": "fourrager", "indices": [0]})
	for id in j.main:
		for b in Regles.BIOMES:
			essais.append({"type": "amenager", "carte": id, "biome": b})
			for i in j.territoire[b].size():
				essais.append({"type": "accueillir", "carte": id, "biome": b, "index": i})
	for b in Regles.BIOMES:
		essais.append({"type": "parcourir", "biome": b})
	for t in ["animal", "lieu"]:
		essais.append({"type": "recruter", "pioche": t})
		for id in etat.marche[t]:
			essais.append({"type": "recruter", "carte": id})
	for a in essais:
		if verifier(ji, a) == "":
			a.joueur = ji
			res.append(a)
	return res


## Vérifie une action principale sans la jouer.
func verifier(ji: int, a: Dictionary) -> String:
	var j := joueur(ji)
	var t: String = a.type
	var cout := cout_case(t)
	var err := ""
	match t:
		"fourrager": err = _verifier_fourrager(j, a, cout)
		"amenager": err = _verifier_amenager(j, a, cout)
		"accueillir": err = _verifier_accueillir(j, a, cout)
		"parcourir": err = ""
		"recruter": err = _verifier_recruter(a)
	if err == "" and j.pieces < cout:
		err = "Il faut 1 pièce : cette action a déjà été prise."
	return err
