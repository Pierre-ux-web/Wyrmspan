extends Control
## Menu principal : nouvelle partie locale, reprise, éditeur de cartes.

var nb_joueurs := 2
var champs_noms: Array[LineEdit] = []
var case_rideau: CheckBox
var boite_noms: VBoxContainer


func _ready() -> void:
	var fond := ColorRect.new()
	fond.color = Style.FOND
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var p := Style.panneau()
	p.custom_minimum_size = Vector2(460, 0)
	centre.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)

	var titre := Style.label("Tanières", 48, Style.OR)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(titre)
	var st := Style.label("Animaux, Lieux de vie et quatre saisons", 16)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(st)
	v.add_child(HSeparator.new())

	var ligne := HBoxContainer.new()
	ligne.add_child(Style.label("Joueurs :", 16))
	for n in [2, 3, 4]:
		var b := Button.new()
		b.text = str(n)
		b.toggle_mode = true
		b.button_pressed = n == nb_joueurs
		b.custom_minimum_size = Vector2(44, 0)
		b.pressed.connect(_choisir_nb.bind(n, ligne))
		ligne.add_child(b)
	v.add_child(ligne)

	boite_noms = VBoxContainer.new()
	v.add_child(boite_noms)
	for i in 4:
		var le := LineEdit.new()
		le.text = "Joueur %d" % (i + 1)
		le.placeholder_text = "Nom du joueur %d" % (i + 1)
		champs_noms.append(le)
		boite_noms.add_child(le)
	_maj_noms()

	case_rideau = CheckBox.new()
	case_rideau.text = "Cacher la main entre deux joueurs (même écran)"
	case_rideau.button_pressed = true
	v.add_child(case_rideau)

	v.add_child(Style.bouton("Nouvelle partie locale", _nouvelle_partie))
	var reprendre := Style.bouton("Reprendre la dernière partie", _reprendre)
	reprendre.disabled = Cartes.charger_partie().is_empty()
	v.add_child(reprendre)
	v.add_child(HSeparator.new())
	v.add_child(Style.bouton("Usine à cartes (éditeur)", func(): get_tree().change_scene_to_file("res://scenes/editeur.tscn")))
	var info := Style.label("%d cartes chargées" % Cartes.toutes().size(), 12, Color(1, 1, 1, 0.6))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	v.add_child(Style.bouton("Quitter", func(): get_tree().quit()))


func _choisir_nb(n: int, ligne: HBoxContainer) -> void:
	nb_joueurs = n
	for b in ligne.get_children():
		if b is Button:
			b.button_pressed = b.text == str(n)
	_maj_noms()


func _maj_noms() -> void:
	for i in champs_noms.size():
		champs_noms[i].visible = i < nb_joueurs


func _nouvelle_partie() -> void:
	var noms: Array = []
	for i in nb_joueurs:
		var n := champs_noms[i].text.strip_edges()
		noms.append(n if n != "" else "Joueur %d" % (i + 1))
	Cartes.config_partie = {"mode": "nouvelle", "noms": noms, "rideau": case_rideau.button_pressed}
	get_tree().change_scene_to_file("res://scenes/partie.tscn")


func _reprendre() -> void:
	Cartes.config_partie = {"mode": "reprise"}
	get_tree().change_scene_to_file("res://scenes/partie.tscn")
