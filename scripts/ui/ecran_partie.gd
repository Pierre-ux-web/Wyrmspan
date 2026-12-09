extends Control
## Écran de jeu. Il ne modifie jamais l'état directement : il envoie des actions
## au moteur via envoyer(). Pour le jeu en ligne, seule cette fonction changera.

const L_TERRITOIRE := 104.0
const L_MAIN := 112.0
const L_MARCHE := 96.0

var moteur := Moteur.new()
var rideau_actif := true
var vue_joueur := -1           # joueur dont on regarde le territoire (-1 = joueur attendu)
var selection_main := ""       # carte de la main sélectionnée
var selection_gm: Array = []   # indices du garde-manger sélectionnés
var dernier_joueur_montre := -1
var message := ""

var col_gauche: VBoxContainer
var zone_gm: HBoxContainer
var zone_territoire: VBoxContainer
var zone_main: HBoxContainer
var titre_main: Label
var zone_marche: GridContainer
var zone_pioches: HBoxContainer
var journal: RichTextLabel
var barre_message: Label
var calque: Control


func _ready() -> void:
	_construire_squelette()
	var cfg: Dictionary = Cartes.config_partie
	if cfg.get("mode") == "reprise":
		var s := Cartes.charger_partie()
		moteur.charger(s.etat, s.cartes)
		rideau_actif = s.get("options", {}).get("rideau", true)
	else:
		var noms: Array = cfg.get("noms", ["Joueur 1", "Joueur 2"])
		moteur.nouvelle_partie(noms, Cartes.toutes())
		rideau_actif = cfg.get("rideau", true)
	rafraichir()


# ---------------------------------------------------------------- Squelette

func _construire_squelette() -> void:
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

	# Colonne gauche : saison, actions, joueurs.
	var pg := Style.panneau()
	pg.custom_minimum_size = Vector2(250, 0)
	h.add_child(pg)
	var sg := ScrollContainer.new()
	sg.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pg.add_child(sg)
	col_gauche = VBoxContainer.new()
	col_gauche.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sg.add_child(col_gauche)

	# Centre : garde-manger, territoire, main.
	var centre := VBoxContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(centre)
	barre_message = Style.label("", 15, Color("ff9f80"))
	centre.add_child(barre_message)
	var pgm := Style.panneau()
	centre.add_child(pgm)
	zone_gm = HBoxContainer.new()
	zone_gm.add_theme_constant_override("separation", 8)
	pgm.add_child(zone_gm)
	var pt := Style.panneau()
	pt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	centre.add_child(pt)
	var st := ScrollContainer.new()
	pt.add_child(st)
	zone_territoire = VBoxContainer.new()
	zone_territoire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st.add_child(zone_territoire)
	var pm := Style.panneau()
	centre.add_child(pm)
	var vm := VBoxContainer.new()
	pm.add_child(vm)
	titre_main = Style.label("Main", 14)
	vm.add_child(titre_main)
	var sm := ScrollContainer.new()
	sm.custom_minimum_size = Vector2(0, L_MAIN * 1.4 + 14)
	sm.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vm.add_child(sm)
	zone_main = HBoxContainer.new()
	sm.add_child(zone_main)

	# Colonne droite : marché, pioches, journal.
	var pd := Style.panneau()
	pd.custom_minimum_size = Vector2(330, 0)
	h.add_child(pd)
	var vd := VBoxContainer.new()
	pd.add_child(vd)
	vd.add_child(Style.label("Marché (Recruter)", 16, Style.OR))
	zone_marche = GridContainer.new()
	zone_marche.columns = 3
	vd.add_child(zone_marche)
	zone_pioches = HBoxContainer.new()
	vd.add_child(zone_pioches)
	vd.add_child(Style.label("Journal", 16, Style.OR))
	journal = RichTextLabel.new()
	journal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	journal.scroll_following = true
	journal.add_theme_font_size_override("normal_font_size", 12)
	vd.add_child(journal)

	calque = Control.new()
	calque.set_anchors_preset(Control.PRESET_FULL_RECT)
	calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(calque)


# ---------------------------------------------------------------- Envoi d'actions

func envoyer(action: Dictionary) -> void:
	action.joueur = moteur.joueur_attendu()
	var err := moteur.jouer(action)
	message = err
	if err == "":
		selection_main = ""
		selection_gm = []
		vue_joueur = -1
		Cartes.sauvegarder_partie(moteur.etat, moteur.cartes, {"rideau": rideau_actif})
	rafraichir()


# ---------------------------------------------------------------- Rafraîchissement

func rafraichir() -> void:
	var e := moteur.etat
	var ja := moteur.joueur_attendu()
	var vu := ja if vue_joueur < 0 else vue_joueur
	barre_message.text = message
	_remplir_gauche(ja)
	_remplir_garde_manger(ja)
	_remplir_territoire(vu, vu == ja)
	_remplir_main(ja)
	_remplir_marche(ja)
	journal.text = "\n".join(e.journal.slice(maxi(0, e.journal.size() - 60)))
	Style.vider(calque)
	calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if moteur.est_finie():
		_afficher_fin()
	elif rideau_actif and ja != dernier_joueur_montre and moteur.etat.joueurs.size() > 1:
		_afficher_rideau(ja)
	elif not e.choix.is_empty():
		_afficher_choix()


func _remplir_gauche(ja: int) -> void:
	Style.vider(col_gauche)
	var e := moteur.etat
	var s: int = mini(e.saison, Regles.NB_SAISONS - 1)
	col_gauche.add_child(Style.label("Saison %d / %d" % [s + 1, Regles.NB_SAISONS], 22, Style.OR))
	var obj := Style.label("Objectif : " + Regles.objectif(e.objectifs[s]).nom, 13)
	obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col_gauche.add_child(obj)
	var bareme: Array = Regles.POINTS_OBJECTIFS[s]
	col_gauche.add_child(Style.label("(%d / %d / %d points)" % bareme, 11, Color(1, 1, 1, 0.6)))
	col_gauche.add_child(HSeparator.new())

	var j := moteur.joueur(ja)
	var t := Style.label("Au tour de " + j.nom, 18, Style.COULEURS_JOUEURS[ja % 4])
	col_gauche.add_child(t)
	col_gauche.add_child(Style.label("Aventuriers restants : %d" % j.aventuriers, 13))
	var voeu := Regles.voeu(j.voeu)
	var lv := Style.label("Vœu secret : %s (%s)" % [voeu.get("nom", ""), Regles.decrire_action(voeu.get("actions", [{}])[0])], 12, Color("b8e994"))
	lv.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col_gauche.add_child(lv)
	var aide := Style.label(_aide(), 12, Color(1, 1, 1, 0.75))
	aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col_gauche.add_child(aide)
	col_gauche.add_child(HSeparator.new())
	col_gauche.add_child(Style.label("Plateau d'actions", 15, Style.OR))
	for a in Regles.ACTIONS:
		var pris: int = e.cases_prises.get(a, 0)
		var cout := "gratuit" if pris == 0 else "1 pièce"
		col_gauche.add_child(Style.label("%s : %s  (prise %d fois)" % [Regles.nom(a), cout, pris], 12))
	var passer := Style.bouton("Passer (+1 pièce)", func(): envoyer({"type": "passer"}))
	passer.disabled = not e.choix.is_empty() or j.aventuriers <= 0
	col_gauche.add_child(passer)
	col_gauche.add_child(HSeparator.new())

	col_gauche.add_child(Style.label("Joueurs", 15, Style.OR))
	for i in e.joueurs.size():
		col_gauche.add_child(_resume_joueur(i, ja))
	col_gauche.add_child(HSeparator.new())
	col_gauche.add_child(Style.bouton("Menu principal", func(): get_tree().change_scene_to_file("res://scenes/menu.tscn")))


func _resume_joueur(i: int, ja: int) -> Control:
	var j := moteur.joueur(i)
	var p := PanelContainer.new()
	var vu := ja if vue_joueur < 0 else vue_joueur
	p.add_theme_stylebox_override("panel", Style.boite(Style.FOND, 6, Style.COULEURS_JOUEURS[i % 4], 3 if i == vu else 1))
	var v := VBoxContainer.new()
	p.add_child(v)
	var l1 := HBoxContainer.new()
	var pion := Style.texture(Style.AVENTURIERS[i % 4])
	if pion:
		var r := TextureRect.new()
		r.texture = pion
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.custom_minimum_size = Vector2(18, 22)
		l1.add_child(r)
	var nom := Style.label(j.nom + ("  (1er)" if i == moteur.etat.premier_joueur else ""), 14, Style.COULEURS_JOUEURS[i % 4])
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l1.add_child(nom)
	l1.add_child(Style.label("%d★" % moteur.score(i).total, 14, Style.OR))
	v.add_child(l1)
	var l2 := HFlowContainer.new()
	l2.add_child(Style.compteur("pieces", j.pieces, 16))
	for r in Regles.RESSOURCES:
		l2.add_child(Style.compteur(r, j.ressources.get(r, 0), 16))
	l2.add_child(Style.compteur("oeufs", moteur.total_oeufs(j), 16))
	v.add_child(l2)
	v.add_child(Style.label("Aventuriers %d · main %d" % [j.aventuriers, j.main.size()], 11, Color(1, 1, 1, 0.7)))
	var voir := Button.new()
	voir.text = "Voir le territoire" if i != vu else "Territoire affiché"
	voir.disabled = i == vu
	voir.pressed.connect(func():
		vue_joueur = -1 if i == ja else i
		rafraichir())
	v.add_child(voir)
	return p


func _aide() -> String:
	if not moteur.etat.choix.is_empty():
		return "Répondez au choix affiché."
	if selection_main != "":
		var c := moteur.carte(selection_main)
		if c.get("type") == "lieu":
			return "Cliquez « Aménager ici » sur un biome surligné."
		return "Cliquez « Accueillir » sur un Lieu de vie libre."
	return "Choisissez : 2 ressources du garde-manger (Fourrager), une carte de votre main (Aménager / Accueillir), « Parcourir » sur un biome, ou une carte du marché (Recruter)."


func _remplir_garde_manger(ja: int) -> void:
	Style.vider(zone_gm)
	var e := moteur.etat
	var cout := moteur.cout_case("fourrager")
	zone_gm.add_child(Style.label("Garde-manger — Fourrager (%s) :" % ("gratuit" if cout == 0 else "1 pièce"), 15, Style.OR))
	var libre: bool = e.choix.is_empty() and moteur.joueur(ja).aventuriers > 0
	for i in e.garde_manger.size():
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = i in selection_gm
		b.disabled = not libre
		b.custom_minimum_size = Vector2(44, 40)
		var cc := CenterContainer.new()
		cc.set_anchors_preset(Control.PRESET_FULL_RECT)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := Style.icone(e.garde_manger[i], 28)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cc.add_child(ic)
		b.add_child(cc)
		b.tooltip_text = Regles.nom(e.garde_manger[i])
		b.pressed.connect(_clic_gm.bind(i))
		zone_gm.add_child(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zone_gm.add_child(sp)
	var j := moteur.joueur(ja)
	zone_gm.add_child(Style.label("Vos ressources :", 13))
	zone_gm.add_child(Style.compteur("pieces", j.pieces, 24))
	for r in Regles.RESSOURCES:
		zone_gm.add_child(Style.compteur(r, j.ressources.get(r, 0), 24))


func _clic_gm(i: int) -> void:
	if i in selection_gm:
		selection_gm.erase(i)
	else:
		selection_gm.append(i)
	var besoin := mini(2, moteur.etat.garde_manger.size())
	if selection_gm.size() >= besoin:
		envoyer({"type": "fourrager", "indices": selection_gm.duplicate()})
	else:
		rafraichir()


func _remplir_territoire(vu: int, interactif: bool) -> void:
	Style.vider(zone_territoire)
	var j := moteur.joueur(vu)
	var titre := Style.label("Territoire de " + j.nom + ("" if interactif else "  (consultation)"), 16, Style.COULEURS_JOUEURS[vu % 4])
	zone_territoire.add_child(titre)
	var libre: bool = interactif and moteur.etat.choix.is_empty() and j.aventuriers > 0
	var sel := moteur.carte(selection_main) if selection_main != "" else {}
	for b in Regles.BIOMES:
		var ligne := PanelContainer.new()
		ligne.add_theme_stylebox_override("panel", Style.boite(Style.COULEURS_BIOMES[b].darkened(0.3), 6))
		zone_territoire.add_child(ligne)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		ligne.add_child(h)
		var info := VBoxContainer.new()
		info.custom_minimum_size = Vector2(150, 0)
		h.add_child(info)
		info.add_child(Style.label(Regles.nom(b), 18, Color.WHITE))
		var g: Dictionary = Regles.GAIN_BIOME[b]
		var gl := Style.label("Parcourir : %s +1 par Animal" % g.texte, 11, Color(1, 1, 1, 0.7))
		gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(gl)
		if interactif:
			var cout := moteur.cout_case("parcourir")
			var bp := Style.bouton("Parcourir" + (" (1 pièce)" if cout else ""), func(): envoyer({"type": "parcourir", "biome": b}))
			bp.disabled = not libre or moteur.verifier(vu, {"type": "parcourir", "biome": b}) != ""
			info.add_child(bp)
			if sel.get("type") == "lieu":
				var act := {"type": "amenager", "carte": selection_main, "biome": b}
				var err := moteur.verifier(vu, act)
				var ba := Style.bouton("Aménager ici", func(): envoyer(act))
				ba.disabled = err != ""
				ba.tooltip_text = err
				if err == "":
					ba.modulate = Style.OR
				info.add_child(ba)
		var places: Array = j.territoire[b]
		for i in Regles.EMPLACEMENTS:
			h.add_child(_case(vu, b, i, places[i] if i < places.size() else {}, interactif and libre, sel))


func _case(vu: int, b: String, i: int, place: Dictionary, interactif: bool, sel: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(L_TERRITOIRE + 6, 0)
	if place.is_empty():
		var vide := Panel.new()
		vide.custom_minimum_size = Vector2(L_TERRITOIRE, L_TERRITOIRE * 1.4)
		vide.add_theme_stylebox_override("panel", Style.boite(Color(0, 0, 0, 0.25), 8, Color(1, 1, 1, 0.15), 1))
		var l := Style.label("Emplacement\nlibre", 11, Color(1, 1, 1, 0.35))
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		vide.add_child(l)
		v.add_child(vide)
		return v
	var lieu := moteur.carte(place.lieu)
	if place.animal != "":
		v.add_child(CarteVue.creer(moteur.carte(place.animal), L_TERRITOIRE))
	else:
		var cv := CarteVue.creer(lieu, L_TERRITOIRE)
		v.add_child(cv)
		if interactif and sel.get("type") == "animal":
			var act := {"type": "accueillir", "carte": selection_main, "biome": b, "index": i}
			var err := moteur.verifier(vu, act)
			var ba := Style.bouton("Accueillir", func(): envoyer(act))
			ba.disabled = err != ""
			ba.tooltip_text = err
			if err == "":
				ba.modulate = Style.OR
			v.add_child(ba)
	var bas := HBoxContainer.new()
	if place.animal != "":
		var nl := Style.label(lieu.get("nom", ""), 10, Color(1, 1, 1, 0.7))
		nl.tooltip_text = "\n".join(lieu.get("effets", []).map(func(e): return Regles.decrire_effet(e)))
		nl.mouse_filter = Control.MOUSE_FILTER_PASS
		nl.clip_text = true
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bas.add_child(nl)
	if moteur.est_bebe(place):
		var n := int(place.get("declenchements", 0))
		var lb := Style.label("Bébé %d/%d" % [mini(n, Regles.DECLENCHEMENTS_SPECIALE), Regles.DECLENCHEMENTS_SPECIALE], 11,
			Style.OR if n >= Regles.DECLENCHEMENTS_SPECIALE else Color("b8e994"))
		lb.tooltip_text = "Déclenchements de sa capacité principale. Au 3e, sa capacité spéciale s'active."
		lb.mouse_filter = Control.MOUSE_FILTER_PASS
		bas.add_child(lb)
	else:
		bas.add_child(Style.compteur("oeufs", place.oeufs, 16))
		bas.add_child(Style.label("/%d" % int(lieu.get("reserve_oeufs", 0)), 10, Color(1, 1, 1, 0.6)))
	v.add_child(bas)
	return v


func _remplir_main(ja: int) -> void:
	Style.vider(zone_main)
	var j := moteur.joueur(ja)
	titre_main.text = "Main de %s (%d/%d) — cliquez une carte pour l'aménager ou l'accueillir" % [j.nom, j.main.size(), Regles.LIMITE_MAIN]
	var libre: bool = moteur.etat.choix.is_empty() and j.aventuriers > 0
	for id in j.main:
		var cv := CarteVue.creer(moteur.carte(id), L_MAIN)
		cv.selectionnee = id == selection_main
		cv.desactivee = not libre
		cv.clique.connect(func(cid):
			selection_main = "" if selection_main == cid else cid
			vue_joueur = -1
			rafraichir())
		zone_main.add_child(cv)


func _remplir_marche(ja: int) -> void:
	Style.vider(zone_marche)
	Style.vider(zone_pioches)
	var e := moteur.etat
	var libre: bool = e.choix.is_empty() and moteur.joueur(ja).aventuriers > 0
	var cout := moteur.cout_case("recruter")
	for t in ["animal", "lieu"]:
		for id in e.marche[t]:
			var cv := CarteVue.creer(moteur.carte(id), L_MARCHE)
			cv.desactivee = not libre or moteur.verifier(ja, {"type": "recruter", "carte": id}) != ""
			cv.tooltip_text = "Cliquer pour recruter (%s)\n%s" % ["gratuit" if cout == 0 else "1 pièce", cv.tooltip_text]
			cv.clique.connect(func(cid): envoyer({"type": "recruter", "carte": cid}))
			zone_marche.add_child(cv)
	for t in ["animal", "lieu"]:
		var b := Style.bouton("Piocher 2 %s (%d)" % ["Animaux" if t == "animal" else "Lieux", e.pioche[t].size()],
			func(): envoyer({"type": "recruter", "pioche": t}))
		b.disabled = not libre or moteur.verifier(ja, {"type": "recruter", "pioche": t}) != ""
		zone_pioches.add_child(b)


# ---------------------------------------------------------------- Fenêtres par-dessus

func _fenetre(largeur := 520.0) -> VBoxContainer:
	calque.mouse_filter = Control.MOUSE_FILTER_STOP
	var voile := ColorRect.new()
	voile.color = Color(0, 0, 0, 0.6)
	voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	calque.add_child(voile)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	calque.add_child(c)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Style.boite(Style.FOND_PANNEAU, 10, Style.OR, 2))
	p.custom_minimum_size = Vector2(largeur, 0)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	return v


func _afficher_rideau(ja: int) -> void:
	var v := _fenetre(420)
	var t := Style.label("À toi, %s !" % moteur.joueur(ja).nom, 28, Style.COULEURS_JOUEURS[ja % 4])
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var dernier: Array = moteur.etat.journal.slice(maxi(0, moteur.etat.journal.size() - 4))
	var j := Style.label("\n".join(dernier), 12, Color(1, 1, 1, 0.7))
	j.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(j)
	v.add_child(Style.bouton("Je suis prêt", func():
		dernier_joueur_montre = ja
		rafraichir()))


func _afficher_choix() -> void:
	var c: Dictionary = moteur.etat.choix
	var v := _fenetre()
	v.add_child(Style.label(moteur.joueur(c.joueur).nom + " doit choisir", 16, Style.COULEURS_JOUEURS[int(c.joueur) % 4]))
	var t := Style.label(c.texte, 15)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var flux := HFlowContainer.new()
	v.add_child(flux)
	for o in c.options:
		var val = o.valeur
		if c.type in ["defausser", "limite_main"]:
			var cv := CarteVue.creer(moteur.carte(val), 100)
			cv.clique.connect(func(_id): envoyer({"type": "repondre", "valeur": val}))
			flux.add_child(cv)
		else:
			flux.add_child(Style.bouton(o.libelle, func(): envoyer({"type": "repondre", "valeur": val})))


func _afficher_fin() -> void:
	var v := _fenetre(720)
	v.add_child(Style.label("Fin de la partie", 28, Style.OR))
	var g := GridContainer.new()
	var cols := ["Joueur", "Cartes", "Œufs", "Objectifs", "Harmonie", "Effets", "Vœu", "Ressources", "Total"]
	var cles := ["cartes", "oeufs", "objectifs", "harmonie", "effets", "voeu", "ressources", "total"]
	g.columns = cols.size()
	g.add_theme_constant_override("h_separation", 16)
	for c in cols:
		g.add_child(Style.label(c, 13, Style.OR))
	var classement: Array = range(moteur.etat.joueurs.size())
	classement.sort_custom(func(a, b): return moteur.score(a).total > moteur.score(b).total)
	for i in classement:
		var s := moteur.score(i)
		g.add_child(Style.label(moteur.joueur(i).nom, 15, Style.COULEURS_JOUEURS[i % 4]))
		for k in cles:
			g.add_child(Style.label(str(s[k]), 15, Style.OR if k == "total" else Style.TEXTE))
	v.add_child(g)
	for i in moteur.etat.joueurs.size():
		v.add_child(Style.label("Vœu de %s : %s" % [moteur.joueur(i).nom, Regles.voeu(moteur.joueur(i).voeu).get("nom", "")], 12, Color(1, 1, 1, 0.7)))
	v.add_child(Style.bouton("Retour au menu", func(): get_tree().change_scene_to_file("res://scenes/menu.tscn")))
