# Format des cartes (base de l'usine à cartes)

Chaque carte est une **donnée JSON**, jamais du code. Le moteur de jeu sait exécuter un petit catalogue d'**actions génériques** ; une carte n'est qu'une combinaison de déclencheurs, conditions et actions. Ajouter une carte = ajouter une entrée de données (via l'éditeur intégré), sans toucher au code.

Les paquets sont des fichiers `*.json` : le paquet de base (`data/paquets/base.json`) est livré avec le jeu, les paquets créés dans l'éditeur sont rangés dans le dossier utilisateur. En ligne, l'hôte envoie ses paquets aux autres joueurs au début de la partie.

## Champs communs
| Champ | Type | Exemple |
|---|---|---|
| `id` | texte unique | `"A0001"` |
| `type` | `"animal"` ou `"lieu"` | |
| `nom`, `texte` | texte | texte d'ambiance optionnel |
| `illustration` | chemin d'image (optionnel) | `"illustrations/loutre.png"` |
| `biomes` | liste parmi `sous_bois`, `riviere`, `falaise` | |
| `points` | entier | |
| `tags` | liste libre | `["nocturne", "aquatique"]` |
| `effets` | liste d'effets (voir plus bas) | |

## Champs propres
- **Animal** : `taille` (`bebe`, `petit`, `moyen`, `grand`), `cout` (ex. `{"lait": 1, "baies": 1}`). Nourritures possibles : `viande`, `lait`, `baies`, `herbe` (et `cristal`, joker).
- **Lieu de vie** : `capacite` (taille max accueillie), `cout_pieces`, `nid` (0–2), `reserve_oeufs`, `bonus_pose` (liste d'actions).

## Effets
```json
{ "declencheur": "en_parcourant",
  "condition": { "type": "possede", "ressource": "lait", "min": 1 },
  "optionnel": true,
  "actions": [ { "type": "payer", "ressource": "lait", "quantite": 1 },
               { "type": "pondre", "quantite": 2 } ] }
```

**Déclencheurs** : `a_l_arrivee`, `en_parcourant`, `fin_de_saison`, `fin_de_partie`, `quand_adversaire_accueille`, `quand_je_fourrage`.

**Actions** (catalogue de départ, extensible) : `gagner`, `payer`, `piocher`, `defausser`, `pondre`, `gagner_aventurier`, `gagner_pieces`, `prendre_garde_manger`, `activer_voisin`, `points_par` (ex. 1 point par Animal ayant le tag X), `donner_a_tous`.

**Conditions** : `possede`, `nb_animaux_biome`, `a_tag_dans_territoire`, `position` (première/dernière place du biome).

Un seul principe pour l'éditeur : il propose ces listes dans des menus déroulants, et chaque nouvelle action ajoutée au moteur apparaît automatiquement dans l'éditeur.

Champ supplémentaire `exemplaires` (1 à 10) : nombre de copies de la carte dans la pioche. Utile surtout pour les Lieux de vie.

Champ `speciale` (Bébés uniquement) : `{"actions": [...]}`, la capacité spéciale jouée une fois, à la 3ᵉ activation des effets du Bébé.
