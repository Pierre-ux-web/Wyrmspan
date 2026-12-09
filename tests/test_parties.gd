extends SceneTree
## Simule des parties complètes avec des coups aléatoires légaux.
## Lancer : godot --headless -s res://tests/test_parties.gd

func _initialize() -> void:
	var donnees = JSON.parse_string(FileAccess.get_file_as_string("res://data/paquets/base.json"))
	var cartes := {}
	for c in donnees.cartes:
		cartes[c.id] = c
	var erreurs := 0
	var nb_parties := 200
	var totaux: Array = []
	var speciales := 0
	for g in nb_parties:
		var m := Moteur.new()
		var n := 2 + g % 3
		var noms: Array = []
		for i in n:
			noms.append("J%d" % (i + 1))
		m.nouvelle_partie(noms, cartes, g)
		var coups := 0
		var hasard := RandomNumberGenerator.new()
		hasard.seed = g * 7919
		while not m.est_finie() and coups < 2000:
			var legales := m.actions_legales()
			if legales.is_empty():
				printerr("Partie %d : aucune action légale (phase %s)" % [g, m.etat.phase])
				erreurs += 1
				break
			# Préférer les actions qui construisent, pour des parties réalistes.
			var pref := legales.filter(func(a): return a.type in ["accueillir", "amenager"])
			var choix = pref[hasard.randi_range(0, pref.size() - 1)] if not pref.is_empty() and hasard.randf() < 0.7 else legales[hasard.randi_range(0, legales.size() - 1)]
			var err := m.jouer(choix)
			if err != "":
				printerr("Partie %d : action légale refusée %s -> %s" % [g, choix, err])
				erreurs += 1
				break
			# Vérifier qu'aucune ressource n'est négative.
			for j in m.etat.joueurs:
				for r in j.ressources:
					if j.ressources[r] < 0:
						printerr("Partie %d : ressource négative %s" % [g, r]); erreurs += 1
				if j.pieces < 0:
					printerr("Partie %d : pièces négatives" % g); erreurs += 1
			coups += 1
		if not m.est_finie():
			printerr("Partie %d non terminée après %d coups" % [g, coups])
			erreurs += 1
		# Bébés : jamais d'œufs ; capacité spéciale au plus une fois.
		for j in m.etat.joueurs:
			for b in Regles.BIOMES:
				for p in j.territoire[b]:
					if m.est_bebe(p) and p.oeufs > 0:
						printerr("Partie %d : un Bébé a des œufs" % g); erreurs += 1
		for ligne in m.etat.journal:
			if "capacité spéciale" in ligne:
				speciales += 1
		# Sauvegarde / rechargement.
		var copie = str_to_var(var_to_str(m.etat))
		var m2 := Moteur.new()
		m2.charger(copie, cartes)
		for i in n:
			totaux.append(m.score(i).total)
			if m2.score(i).total != m.score(i).total:
				printerr("Partie %d : score différent après rechargement" % g); erreurs += 1
	totaux.sort()
	print("Capacités spéciales de Bébés déclenchées : %d" % speciales)
	if speciales == 0:
		printerr("Aucune capacité spéciale déclenchée"); erreurs += 1
	print("Parties : %d, erreurs : %d, score min %d / médian %d / max %d" % [nb_parties, erreurs, totaux[0], totaux[totaux.size() / 2], totaux[-1]])
	quit(1 if erreurs > 0 else 0)
