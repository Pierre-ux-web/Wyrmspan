class_name Style
## Couleurs, icônes et petits constructeurs d'interface partagés.

const ICONES := {
	"viande": "res://Docs/ressources/Viande.png",
	"lait": "res://Docs/ressources/Lait.png",
	"cristal": "res://Docs/ressources/Crystal.png",
	"pieces": "res://Docs/ressources/Piece1.png",
	"oeufs": "res://Docs/ressources/Oeuf1.png",
}
const AVENTURIERS := [
	"res://Docs/pions/Aventurier1.png", "res://Docs/pions/Aventurier2.png",
	"res://Docs/pions/Aventurier3.png", "res://Docs/pions/Aventurier4.png",
]
const COULEURS_RESSOURCES := {
	"viande": Color("c0504d"), "lait": Color("e8e4d8"), "baies": Color("8e44ad"),
	"herbe": Color("6ab04c"), "cristal": Color("5dade2"), "pieces": Color("f1c40f"), "oeufs": Color("f5f0e1"),
}
const COULEURS_BIOMES := {
	"sous_bois": Color("2f4a2a"), "riviere": Color("1f3f5a"), "falaise": Color("54463a"),
}
const COULEURS_JOUEURS := [Color("e74c3c"), Color("3498db"), Color("2ecc71"), Color("f39c12")]
const FOND := Color("1b1d22")
const FOND_PANNEAU := Color("2a2d35")
const TEXTE := Color("ecf0f1")
const OR := Color("f1c40f")


static var _cache := {}


## Charge une image du projet (res://) ou un fichier quelconque du disque (illustrations).
static func texture(chemin: String) -> Texture2D:
	if chemin == "":
		return null
	if _cache.has(chemin):
		return _cache[chemin]
	var t: Texture2D = null
	if chemin.begins_with("res://") and ResourceLoader.exists(chemin):
		t = load(chemin)
	elif FileAccess.file_exists(chemin):
		var img := Image.load_from_file(chemin)
		if img:
			t = ImageTexture.create_from_image(img)
	_cache[chemin] = t
	return t


## Icône d'une ressource : image si elle existe, sinon pastille colorée avec initiale.
static func icone(ressource: String, taille := 22) -> Control:
	var tex := texture(ICONES.get(ressource, ""))
	if tex:
		var r := TextureRect.new()
		r.texture = tex
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.custom_minimum_size = Vector2(taille, taille)
		r.tooltip_text = Regles.nom(ressource)
		return r
	var p := Panel.new()
	p.custom_minimum_size = Vector2(taille, taille)
	var sb := StyleBoxFlat.new()
	sb.bg_color = COULEURS_RESSOURCES.get(ressource, Color.GRAY)
	sb.set_corner_radius_all(taille / 2)
	p.add_theme_stylebox_override("panel", sb)
	p.tooltip_text = Regles.nom(ressource)
	var l := Label.new()
	l.text = Regles.nom(ressource).left(1)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.add_theme_font_size_override("font_size", int(taille * 0.6))
	l.add_theme_color_override("font_color", Color.BLACK if sb.bg_color.get_luminance() > 0.5 else Color.WHITE)
	p.add_child(l)
	return p


## Icône + nombre.
static func compteur(ressource: String, n: int, taille := 22) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	h.add_child(icone(ressource, taille))
	h.add_child(label(str(n), int(taille * 0.75)))
	return h


static func label(texte: String, taille := 14, couleur := TEXTE) -> Label:
	var l := Label.new()
	l.text = texte
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	return l


static func boite(couleur: Color, rayon := 6, bord := Color.TRANSPARENT, epaisseur := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = couleur
	sb.set_corner_radius_all(rayon)
	sb.set_content_margin_all(6)
	if epaisseur > 0:
		sb.border_color = bord
		sb.set_border_width_all(epaisseur)
	return sb


static func panneau(couleur := FOND_PANNEAU) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", boite(couleur))
	return p


static func bouton(texte: String, rappel: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.pressed.connect(rappel)
	return b


static func vider(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()
