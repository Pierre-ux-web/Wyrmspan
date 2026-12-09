class_name CarteVue
extends PanelContainer
## Affiche une carte Animal ou Lieu de vie à partir de ses données.
## Utilisée en jeu et dans l'aperçu de l'éditeur : le rendu est donc identique.

signal clique(id: String)

var donnees: Dictionary = {}
var selectionnee := false:
	set(v):
		selectionnee = v
		_appliquer_style()
var desactivee := false:
	set(v):
		desactivee = v
		modulate = Color(1, 1, 1, 0.45) if v else Color.WHITE
var largeur := 160.0


static func creer(carte: Dictionary, l := 160.0) -> CarteVue:
	var v := CarteVue.new()
	v.largeur = l
	v.donnees = carte
	return v


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_sur_entree)
	construire()


func construire() -> void:
	Style.vider(self)
	custom_minimum_size = Vector2(largeur, largeur * 1.4)
	_appliquer_style()
	var c := donnees
	var echelle := largeur / 160.0
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(3 * echelle))
	add_child(v)

	var tete := HBoxContainer.new()
	var nom := Style.label(str(c.get("nom", "?")), int(14 * echelle), Color.WHITE)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tete.add_child(nom)
	var pts := Style.label("%d★" % int(c.get("points", 0)), int(14 * echelle), Style.OR)
	tete.add_child(pts)
	v.add_child(tete)

	var biomes: Array[String] = []
	for b in c.get("biomes", []):
		biomes.append(Regles.nom(b))
	var sous_titre := Regles.nom(c.get("type", "animal"))
	if c.get("type") == "animal":
		sous_titre += " · " + Regles.nom(c.get("taille", "petit"))
	else:
		sous_titre += " · jusqu'à " + Regles.nom(c.get("capacite", "petit")).to_lower()
	v.add_child(Style.label(sous_titre, int(10 * echelle), Color(1, 1, 1, 0.75)))
	v.add_child(Style.label(" / ".join(biomes), int(10 * echelle), Color(1, 1, 1, 0.75)))

	var tex := Style.texture(str(c.get("illustration", "")))
	if tex:
		var img := TextureRect.new()
		img.texture = tex
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.custom_minimum_size = Vector2(0, largeur * 0.4)
		v.add_child(img)

	var cout := HBoxContainer.new()
	cout.add_theme_constant_override("separation", 2)
	if c.get("type") == "animal":
		var dico: Dictionary = c.get("cout", {})
		for r in dico:
			for k in int(dico[r]):
				cout.add_child(Style.icone(r, int(18 * echelle)))
	else:
		cout.add_child(Style.compteur("pieces", int(c.get("cout_pieces", 0)), int(18 * echelle)))
		cout.add_child(Style.label("  nid %d · réserve %d" % [int(c.get("nid", 0)), int(c.get("reserve_oeufs", 0))], int(10 * echelle)))
	v.add_child(cout)

	var textes: Array[String] = []
	if not c.get("bonus_pose", []).is_empty():
		var acts: Array[String] = []
		for a in c.bonus_pose:
			acts.append(Regles.decrire_action(a))
		textes.append("Bonus de pose : " + ", ".join(acts) + ".")
	for e in c.get("effets", []):
		textes.append(Regles.decrire_effet(e))
	if c.get("taille") == "bebe":
		var sp := Regles.decrire_speciale(c)
		if sp != "":
			textes.append(sp)
		textes.append("Pas d'œufs.")
	var tags: Array = c.get("tags", [])
	if not tags.is_empty():
		textes.append("[" + ", ".join(tags) + "]")
	var corps := Style.label("\n".join(textes), int(10 * echelle), Color(1, 1, 1, 0.9))
	corps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(corps)
	tooltip_text = "\n".join(textes)


func _appliquer_style() -> void:
	var fond: Color
	var bs: Array = donnees.get("biomes", ["sous_bois"])
	fond = Style.COULEURS_BIOMES.get(bs[0] if not bs.is_empty() else "sous_bois", Style.FOND_PANNEAU)
	if donnees.get("type") == "lieu":
		fond = fond.darkened(0.25)
	var bord := Style.OR if selectionnee else (Color("8a6d3b") if donnees.get("type") == "lieu" else Color(1, 1, 1, 0.25))
	add_theme_stylebox_override("panel", Style.boite(fond, 8, bord, 4 if selectionnee else 2))


func _sur_entree(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and not desactivee:
		clique.emit(str(donnees.get("id", "")))
