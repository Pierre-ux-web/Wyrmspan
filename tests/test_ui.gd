extends SceneTree
## Ouvre chaque écran et joue une partie entière via l'écran de jeu.
## Lancer : godot --headless -s res://tests/test_ui.gd

func _initialize() -> void:
	_lancer.call_deferred()


func _lancer() -> void:
	var cartes = root.get_node("Cartes")
	print("Cartes chargées : ", cartes.toutes().size())
	var menu = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	menu.queue_free()

	var ed = load("res://scenes/editeur.tscn").instantiate()
	root.add_child(ed)
	await process_frame
	ed._nouvelle("animal")
	ed._dupliquer()
	ed._nouvelle("lieu")
	await process_frame
	ed._supprimer()
	ed._supprimer()
	ed._supprimer()
	print("Éditeur OK, cartes dans le paquet : ", ed._paquet().cartes.size())
	ed.queue_free()
	cartes.recharger()

	cartes.config_partie = {"mode": "nouvelle", "noms": ["Ana", "Bob", "Cléo"], "rideau": true}
	var ecran = load("res://scenes/partie.tscn").instantiate()
	root.add_child(ecran)
	await process_frame
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 3
	var coups := 0
	while not ecran.moteur.est_finie() and coups < 1500:
		ecran.dernier_joueur_montre = ecran.moteur.joueur_attendu()
		var leg: Array = ecran.moteur.actions_legales()
		var pref := leg.filter(func(a): return a.type in ["accueillir", "amenager"])
		var a = pref.pick_random() if not pref.is_empty() and hasard.randf() < 0.7 else leg[hasard.randi_range(0, leg.size() - 1)]
		if a.type == "amenager" or a.type == "accueillir":
			ecran.selection_main = a.carte
			ecran.rafraichir()
		ecran.envoyer(a.duplicate())
		if ecran.message != "":
			printerr("Erreur UI : ", ecran.message, " ", a)
			quit(1)
			return
		coups += 1
		if coups % 50 == 0:
			await process_frame
	await process_frame
	print("Partie via l'écran : %d coups, finie = %s" % [coups, ecran.moteur.est_finie()])
	for i in 3:
		print("  ", ecran.moteur.joueur(i).nom, " : ", ecran.moteur.score(i))
	# Reprise de la sauvegarde.
	cartes.config_partie = {"mode": "reprise"}
	var e2 = load("res://scenes/partie.tscn").instantiate()
	root.add_child(e2)
	await process_frame
	print("Reprise OK, finie = ", e2.moteur.est_finie())
	quit(0)
