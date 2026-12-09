extends Control
## Usine à cartes : créer, modifier, dupliquer et supprimer des cartes,
## rangées par paquets (fichiers JSON). L'aperçu utilise le même rendu que le jeu.
## Les menus d'effets sont générés depuis Regles.ACTIONS_EFFETS et Regles.CONDITIONS.

var paquet_index := 0
var carte_courante: Dictionary = {}
var modifie := false

var choix_paquet: OptionButton
var case_actif: CheckBox
var recherche: LineEdit
var filtre_type: OptionButton
var liste: ItemList
var formulaire: VBoxContainer
var apercu: CenterContainer
var etat_label: Label
var dialogue_image: FileDialog
var ids_liste: Array = []


func _ready() -> void:
	var fond := ColorRect.new()
	fond.color = Style.FOND
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var marge := MarginContainer.new()
	marge.set_anchors_preset(Control.PRESET_FULL_RECT)
	for c in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + c, 8)
	add_child(marge)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	marge.add_child(h)

	# Gauche : paquets et liste des cartes.
	var pg := Style.panneau()
	pg.custom_minimum_size = Vector2(320, 0)
	h.add_child(pg)
	var vg := VBoxContainer.new()
	pg.add_child(vg)
	vg.add_child(Style.label("Usine à cartes", 22, Style.OR))
	vg.add_child(Style.label("Paquet :", 13))
	choix_paquet = OptionButton.new()
	choix_paquet.item_selected.connect(func(i): _changer_paquet(i))
	vg.add_child(choix_paquet)
	var hp := HBoxContainer.new()
	case_actif = CheckBox.new()
	case_actif.text = "Utilisé en partie"
	case_actif.toggled.connect(func(v):
		_paquet().actif = v
		_marquer())
	hp.add_child(case_actif)
	hp.add_child(Style.bouton("Nouveau paquet", _nouveau_paquet))
	vg.add_child(hp)
	vg.add_child(HSeparator.new())
	recherche = LineEdit.new()
	recherche.placeholder_text = "Rechercher (nom, id, tag)…"
	recherche.text_changed.connect(func(_t): _remplir_liste())
	vg.add_child(recherche)
	filtre_type = OptionButton.new()
	for t in ["Toutes", "Animaux", "Lieux de vie"]:
		filtre_type.add_item(t)
	filtre_type.item_selected.connect(func(_i): _remplir_liste())
	vg.add_child(filtre_type)
	liste = ItemList.new()
	liste.size_flags_vertical = Control.SIZE_EXPAND_FILL
	liste.item_selected.connect(func(i): _ouvrir(ids_liste[i]))
	vg.add_child(liste)
	var hb := HFlowContainer.new()
	hb.add_child(Style.bouton("+ Animal", func(): _nouvelle("animal")))
	hb.add_child(Style.bouton("+ Lieu de vie", func(): _nouvelle("lieu")))
	hb.add_child(Style.bouton("Dupliquer", _dupliquer))
	hb.add_child(Style.bouton("Supprimer", _supprimer))
	vg.add_child(hb)

	# Centre : formulaire.
	var pc := Style.panneau()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(pc)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pc.add_child(sc)
	formulaire = VBoxContainer.new()
	formulaire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	formulaire.add_theme_constant_override("separation", 6)
	sc.add_child(formulaire)

	# Droite : aperçu et enregistrement.
	var pd := Style.panneau()
	pd.custom_minimum_size = Vector2(300, 0)
	h.add_child(pd)
	var vd := VBoxContainer.new()
	pd.add_child(vd)
	vd.add_child(Style.label("Aperçu (rendu du jeu)", 15, Style.OR))
	apercu = CenterContainer.new()
	apercu.custom_minimum_size = Vector2(0, 340)
	vd.add_child(apercu)
	vd.add_child(Style.bouton("Enregistrer le paquet", _enregistrer))
	etat_label = Style.label("", 12)
	etat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vd.add_child(etat_label)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vd.add_child(sp)
	vd.add_child(Style.bouton("Recharger depuis les fichiers", func():
		Cartes.recharger()
		modifie = false
		_remplir_paquets()))
	vd.add_child(Style.bouton("Retour au menu", _quitter))

	dialogue_image = FileDialog.new()
	dialogue_image.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialogue_image.access = FileDialog.ACCESS_FILESYSTEM
	dialogue_image.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Images"])
	dialogue_image.file_selected.connect(func(p):
		carte_courante.illustration = p
		_marquer()
		_construire_formulaire())
	add_child(dialogue_image)

	_remplir_paquets()


# ---------------------------------------------------------------- Paquets et liste

func _paquet() -> Dictionary:
	return Cartes.paquets[paquet_index] if paquet_index < Cartes.paquets.size() else {}


func _remplir_paquets() -> void:
	choix_paquet.clear()
	for p in Cartes.paquets:
		choix_paquet.add_item("%s (%d cartes)" % [p.nom, p.cartes.size()])
	if Cartes.paquets.is_empty():
		Cartes.nouveau_paquet("Mes cartes")
		_remplir_paquets()
		return
	paquet_index = clampi(paquet_index, 0, Cartes.paquets.size() - 1)
	choix_paquet.select(paquet_index)
	case_actif.set_pressed_no_signal(_paquet().actif)
	_remplir_liste()
	var cartes: Array = _paquet().cartes
	if carte_courante.is_empty() or not carte_courante in cartes:
		carte_courante = cartes[0] if not cartes.is_empty() else {}
	_construire_formulaire()


func _changer_paquet(i: int) -> void:
	paquet_index = i
	carte_courante = {}
	_remplir_paquets()


func _nouveau_paquet() -> void:
	var n := 1
	var noms := Cartes.paquets.map(func(p): return p.nom)
	while ("Extension %d" % n) in noms:
		n += 1
	Cartes.nouveau_paquet("Extension %d" % n)
	paquet_index = Cartes.paquets.size() - 1
	carte_courante = {}
	_remplir_paquets()
	etat_label.text = "Paquet créé dans le dossier utilisateur. Renommez-le dans le champ « Nom du paquet »."


func _remplir_liste() -> void:
	liste.clear()
	ids_liste.clear()
	var q := recherche.text.to_lower()
	var cartes: Array = _paquet().get("cartes", [])
	for c in cartes:
		var t := filtre_type.selected
		if t == 1 and c.get("type") != "animal" or t == 2 and c.get("type") != "lieu":
			continue
		var texte := ("%s %s %s" % [c.get("id", ""), c.get("nom", ""), " ".join(c.get("tags", []))]).to_lower()
		if q != "" and not q in texte:
			continue
		liste.add_item("%s  %s  %s" % ["🐾" if c.get("type") == "animal" else "⌂", c.get("id", ""), c.get("nom", "")])
		ids_liste.append(c)
		if c == carte_courante:
			liste.select(liste.item_count - 1)


func _ouvrir(c: Dictionary) -> void:
	carte_courante = c
	_construire_formulaire()


func _nouvelle(type: String) -> void:
	var c := {"id": Cartes.id_libre(type), "type": type, "nom": "Nouvelle carte", "biomes": ["sous_bois"], "points": 1, "tags": [], "effets": []}
	if type == "animal":
		c.taille = "petit"
		c.cout = {"viande": 1}
	else:
		c.capacite = "petit"
		c.cout_pieces = 1
		c.nid = 1
		c.reserve_oeufs = 3
		c.bonus_pose = []
	_paquet().cartes.append(c)
	carte_courante = c
	_marquer()
	_remplir_liste()
	_construire_formulaire()


func _dupliquer() -> void:
	if carte_courante.is_empty():
		return
	var c: Dictionary = carte_courante.duplicate(true)
	c.id = Cartes.id_libre(c.type)
	c.nom = str(c.nom) + " (copie)"
	_paquet().cartes.append(c)
	carte_courante = c
	_marquer()
	_remplir_liste()
	_construire_formulaire()


func _supprimer() -> void:
	if carte_courante.is_empty():
		return
	_paquet().cartes.erase(carte_courante)
	carte_courante = {}
	_marquer()
	_remplir_paquets()


func _enregistrer() -> void:
	var doublons := _ids_en_double()
	if not doublons.is_empty():
		etat_label.text = "Id en double : %s. Corrigez avant d'enregistrer." % ", ".join(doublons)
		return
	var err := Cartes.enregistrer(_paquet())
	if err != "":
		etat_label.text = err
		return
	modifie = false
	etat_label.text = "Enregistré dans %s" % ProjectSettings.globalize_path(_paquet().chemin)
	var sel := paquet_index
	_remplir_paquets()
	paquet_index = sel


func _ids_en_double() -> Array:
	var vus := {}
	var res: Array = []
	for p in Cartes.paquets:
		for c in p.cartes:
			var id := str(c.get("id", ""))
			if vus.has(id) and not id in res:
				res.append(id)
			vus[id] = true
	return res


func _marquer() -> void:
	modifie = true
	etat_label.text = "Modifications non enregistrées."
	_maj_apercu()


func _quitter() -> void:
	if modifie:
		etat_label.text = "Modifications non enregistrées : enregistrez, ou cliquez « Recharger » pour les abandonner."
		return
	Cartes.recharger()
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


# ---------------------------------------------------------------- Formulaire

func _maj_apercu() -> void:
	Style.vider(apercu)
	if not carte_courante.is_empty():
		apercu.add_child(CarteVue.creer(carte_courante, 220))
	var idx := ids_liste.find(carte_courante)
	if idx >= 0:
		var c := carte_courante
		liste.set_item_text(idx, "%s  %s  %s" % ["🐾" if c.get("type") == "animal" else "⌂", c.get("id", ""), c.get("nom", "")])


func _construire_formulaire() -> void:
	Style.vider(formulaire)
	_maj_apercu()
	var p := _paquet()
	formulaire.add_child(_ligne("Nom du paquet", _texte(p.nom, func(t):
		p.nom = t
		_marquer())))
	formulaire.add_child(HSeparator.new())
	var c := carte_courante
	if c.is_empty():
		formulaire.add_child(Style.label("Aucune carte : créez-en une avec « + Animal » ou « + Lieu de vie ».", 14))
		return
	formulaire.add_child(Style.label(Regles.nom(c.type), 20, Style.OR))
	formulaire.add_child(_ligne("Identifiant", _texte(c.id, func(t):
		c.id = t.strip_edges()
		_marquer())))
	formulaire.add_child(_ligne("Nom", _texte(c.get("nom", ""), func(t):
		c.nom = t
		_marquer())))
	formulaire.add_child(_ligne("Points", _entier(int(c.get("points", 0)), func(v):
		c.points = v
		_marquer(), 0, 30)))
	formulaire.add_child(_ligne("Exemplaires dans la pioche", _entier(int(c.get("exemplaires", 1)), func(v):
		c.exemplaires = v
		_marquer(), 1, 10)))
	formulaire.add_child(_ligne("Biomes", _cases(Regles.BIOMES, c.get("biomes", []), func(l):
		c.biomes = l
		_marquer())))
	formulaire.add_child(_ligne("Tags (virgules)", _texte(", ".join(c.get("tags", [])), func(t):
		var tags: Array = []
		for x in t.split(","):
			if x.strip_edges() != "":
				tags.append(x.strip_edges())
		c.tags = tags
		_marquer())))
	var hi := HBoxContainer.new()
	var champ_img := _texte(c.get("illustration", ""), func(t):
		c.illustration = t
		_marquer())
	champ_img.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hi.add_child(champ_img)
	hi.add_child(Style.bouton("Choisir…", func(): dialogue_image.popup_centered(Vector2i(800, 500))))
	formulaire.add_child(_ligne("Illustration", hi))

	if c.type == "animal":
		formulaire.add_child(_ligne("Taille", _menu(Regles.TAILLES, c.get("taille", "petit"), func(v):
			c.taille = v
			_marquer()
			_construire_formulaire())))
		if c.get("taille") == "bebe":
			if not c.has("speciale"):
				c.speciale = {"actions": []}
			formulaire.add_child(Style.label("Capacité spéciale (au 3e déclenchement, une seule fois)", 15, Style.OR))
			formulaire.add_child(Style.label("Un Bébé n'a jamais d'œufs sur son Lieu de vie.", 12, Color(1, 1, 1, 0.7)))
			formulaire.add_child(_liste_actions(c.speciale.actions))
		var hc := HFlowContainer.new()
		for r in Regles.RESSOURCES:
			var bloc := HBoxContainer.new()
			bloc.add_child(Style.icone(r, 20))
			bloc.add_child(_entier(int(c.get("cout", {}).get(r, 0)), func(v):
				if not c.has("cout"):
					c.cout = {}
				if v > 0:
					c.cout[r] = v
				else:
					c.cout.erase(r)
				_marquer(), 0, 9))
			hc.add_child(bloc)
		formulaire.add_child(_ligne("Coût", hc))
	else:
		formulaire.add_child(_ligne("Capacité", _menu(Regles.CAPACITES, c.get("capacite", "petit"), func(v):
			c.capacite = v
			_marquer())))
		formulaire.add_child(_ligne("Coût en pièces", _entier(int(c.get("cout_pieces", 0)), func(v):
			c.cout_pieces = v
			_marquer(), 0, 9)))
		formulaire.add_child(_ligne("Nid (œufs/saison)", _entier(int(c.get("nid", 0)), func(v):
			c.nid = v
			_marquer(), 0, 5)))
		formulaire.add_child(_ligne("Réserve d'œufs", _entier(int(c.get("reserve_oeufs", 0)), func(v):
			c.reserve_oeufs = v
			_marquer(), 0, 12)))
		if not c.has("bonus_pose"):
			c.bonus_pose = []
		formulaire.add_child(Style.label("Bonus de pose", 15, Style.OR))
		formulaire.add_child(_liste_actions(c.bonus_pose))

	formulaire.add_child(HSeparator.new())
	formulaire.add_child(Style.label("Effets", 18, Style.OR))
	if not c.has("effets"):
		c.effets = []
	for i in c.effets.size():
		formulaire.add_child(_bloc_effet(c.effets, i))
	formulaire.add_child(Style.bouton("+ Ajouter un effet", func():
		c.effets.append({"declencheur": "en_parcourant", "actions": [{"type": "gagner", "ressource": "viande", "quantite": 1}]})
		_marquer()
		_construire_formulaire()))


func _bloc_effet(effets: Array, i: int) -> Control:
	var e: Dictionary = effets[i]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Style.boite(Style.FOND, 6, Color(1, 1, 1, 0.2), 1))
	var v := VBoxContainer.new()
	p.add_child(v)
	var h := HBoxContainer.new()
	h.add_child(Style.label("Effet %d" % (i + 1), 14, Style.OR))
	h.add_child(_menu(Regles.DECLENCHEURS.keys(), e.get("declencheur", "en_parcourant"), func(val):
		e.declencheur = val
		_marquer(), Regles.DECLENCHEURS))
	var opt := CheckBox.new()
	opt.text = "Optionnel"
	opt.button_pressed = e.get("optionnel", false)
	opt.toggled.connect(func(val):
		if val:
			e.optionnel = true
		else:
			e.erase("optionnel")
		_marquer())
	h.add_child(opt)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	h.add_child(Style.bouton("Supprimer l'effet", func():
		effets.remove_at(i)
		_marquer()
		_construire_formulaire()))
	v.add_child(h)

	# Condition.
	var hc := HBoxContainer.new()
	hc.add_child(Style.label("Condition :", 13))
	var types_cond: Array = [""] + Regles.CONDITIONS.keys()
	var libelles := {"": "aucune"}
	for k in Regles.CONDITIONS:
		libelles[k] = Regles.CONDITIONS[k].libelle
	var cond: Dictionary = e.get("condition", {})
	hc.add_child(_menu(types_cond, cond.get("type", ""), func(val):
		if val == "":
			e.erase("condition")
		else:
			e.condition = _valeurs_defaut(val, Regles.CONDITIONS[val].params)
		_marquer()
		_construire_formulaire(), libelles))
	if not cond.is_empty() and Regles.CONDITIONS.has(cond.get("type", "")):
		_params(hc, cond, Regles.CONDITIONS[cond.type].params)
	v.add_child(hc)

	v.add_child(Style.label("Actions (dans l'ordre) :", 13))
	if not e.has("actions"):
		e.actions = []
	v.add_child(_liste_actions(e.actions))
	return p


func _liste_actions(actions: Array) -> Control:
	var v := VBoxContainer.new()
	var libelles := {}
	for k in Regles.ACTIONS_EFFETS:
		libelles[k] = Regles.ACTIONS_EFFETS[k].libelle
	for i in actions.size():
		var a: Dictionary = actions[i]
		var h := HFlowContainer.new()
		h.add_child(_menu(Regles.ACTIONS_EFFETS.keys(), a.get("type", "gagner"), func(val):
			actions[i] = _valeurs_defaut(val, Regles.ACTIONS_EFFETS[val].params)
			_marquer()
			_construire_formulaire(), libelles))
		if Regles.ACTIONS_EFFETS.has(a.get("type", "")):
			_params(h, a, Regles.ACTIONS_EFFETS[a.type].params)
		h.add_child(Style.bouton("✕", func():
			actions.remove_at(i)
			_marquer()
			_construire_formulaire()))
		v.add_child(h)
	v.add_child(Style.bouton("+ action", func():
		actions.append({"type": "gagner", "ressource": "viande", "quantite": 1})
		_marquer()
		_construire_formulaire()))
	return v


func _valeurs_defaut(type: String, params: Dictionary) -> Dictionary:
	var d := {"type": type}
	for p in params:
		match params[p]:
			"entier": d[p] = 1
			"tag", "texte": d[p] = ""
			_: d[p] = Regles.CHOIX_PARAMS.get(params[p], [""])[0]
	return d


func _params(parent: Control, d: Dictionary, params: Dictionary) -> void:
	for p in params:
		var t: String = params[p]
		parent.add_child(Style.label(p + " :", 12, Color(1, 1, 1, 0.7)))
		match t:
			"entier":
				parent.add_child(_entier(int(d.get(p, 1)), func(v):
					d[p] = v
					_marquer(), -5, 20))
			"tag", "texte":
				var le := _texte(str(d.get(p, "")), func(v):
					d[p] = v
					_marquer())
				le.custom_minimum_size = Vector2(110, 0)
				parent.add_child(le)
			_:
				parent.add_child(_menu(Regles.CHOIX_PARAMS.get(t, []), d.get(p, ""), func(v):
					d[p] = v
					_marquer()))


# ---------------------------------------------------------------- Petits champs

func _ligne(titre: String, champ: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := Style.label(titre, 13)
	l.custom_minimum_size = Vector2(150, 0)
	h.add_child(l)
	champ.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(champ)
	return h


func _texte(valeur: String, rappel: Callable) -> LineEdit:
	var le := LineEdit.new()
	le.text = valeur
	le.text_changed.connect(rappel)
	return le


func _entier(valeur: int, rappel: Callable, mini_ := 0, maxi_ := 20) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = mini_
	s.max_value = maxi_
	s.value = valeur
	s.value_changed.connect(func(v): rappel.call(int(v)))
	return s


func _menu(valeurs: Array, courante, rappel: Callable, libelles: Dictionary = {}) -> OptionButton:
	var o := OptionButton.new()
	for v in valeurs:
		o.add_item(str(libelles.get(v, Regles.nom(v) if str(v) != "" else "—")))
	var idx := valeurs.find(courante)
	o.select(maxi(0, idx))
	o.item_selected.connect(func(i): rappel.call(valeurs[i]))
	return o


func _cases(valeurs: Array, cochees: Array, rappel: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	var etat: Array = cochees.duplicate()
	for v in valeurs:
		var cb := CheckBox.new()
		cb.text = Regles.nom(v)
		cb.button_pressed = v in etat
		cb.toggled.connect(func(on):
			if on and not v in etat:
				etat.append(v)
			elif not on:
				etat.erase(v)
			var ordonne: Array = []
			for x in valeurs:
				if x in etat:
					ordonne.append(x)
			rappel.call(ordonne))
		h.add_child(cb)
	return h
