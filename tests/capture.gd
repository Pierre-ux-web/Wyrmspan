extends SceneTree
## Captures d'écran (nécessite un affichage) : godot -s res://tests/capture.gd

func _initialize() -> void:
	_lancer.call_deferred()


func _lancer() -> void:
	var cartes = root.get_node("Cartes")
	cartes.config_partie = {"mode": "nouvelle", "noms": ["Ana", "Bob"], "rideau": false}
	var ecran = load("res://scenes/partie.tscn").instantiate()
	root.add_child(ecran)
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 5
	for k in 14:
		var leg: Array = ecran.moteur.actions_legales()
		var pref := leg.filter(func(a): return a.type in ["accueillir", "amenager"])
		ecran.envoyer((pref.pick_random() if not pref.is_empty() else leg.pick_random()).duplicate())
	var main: Array = ecran.moteur.joueur(ecran.moteur.joueur_attendu()).main
	for id in main:
		if ecran.moteur.carte(id).type == "animal":
			ecran.selection_main = id
	ecran.rafraichir()
	for i in 5:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/partie.png")
	ecran.queue_free()
	var ed = load("res://scenes/editeur.tscn").instantiate()
	root.add_child(ed)
	for i in 3:
		await process_frame
	ed._ouvrir(cartes.paquets[0].cartes.filter(func(c): return c.id == "A0026")[0])
	for i in 5:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/editeur.png")
	quit()
