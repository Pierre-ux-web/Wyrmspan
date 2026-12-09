# Tanières

Jeu de construction de moteur pour 2 à 4 joueurs : on aménage des **Lieux de vie** dans trois biomes, on y accueille des **Animaux**, et leurs pouvoirs s'enchaînent sur quatre saisons. Fait avec **Godot 4.6** (GDScript).

## Lancer
1. Ouvrir le dossier dans Godot 4.6 (`project.godot`).
2. F5 : menu principal → *Nouvelle partie locale* ou *Usine à cartes*.

## Organisation
| Dossier | Contenu |
|---|---|
| `conception/` | Règles et format des cartes |
| `data/paquets/` | Paquets de cartes livrés (JSON) |
| `scripts/core/` | Logique du jeu, sans affichage (`moteur.gd`, `regles.gd`, `cartes.gd`) |
| `scripts/ui/` | Écrans : menu, partie, éditeur de cartes, rendu d'une carte |
| `tests/` | Simulations de parties et captures d'écran |
| `Docs/` | Visuels (ressources, pions, plateaux…) |

## Usine à cartes
Les cartes sont des données : chaque effet combine un déclencheur, une condition facultative et des actions génériques (catalogue dans `scripts/core/regles.gd`). Les paquets créés dans l'éditeur sont rangés dans le dossier utilisateur de Godot (`user://paquets/`). Le paquet de base est réécrit directement dans `data/paquets/` quand on lance le jeu depuis l'éditeur Godot.

## Tests
```
godot --headless -s res://tests/test_parties.gd   # 200 parties aléatoires
godot --headless -s res://tests/test_ui.gd        # écrans + une partie complète via l'interface
```
