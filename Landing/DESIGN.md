# DESIGN - thelastrewind.com

Site vitrine d'une page. La page est une cassette VHS d'Ashes City lue dans le projecteur du Paladium : le défilement fait avancer la bande (compteur en haut à gauche, chapitre en cours) et « Rembobiner » la ramène au début avec un effet de bande qui défile à l'envers.

## Couleurs (reprises du jeu)
| Rôle | Valeur |
|---|---|
| Fond nuit | `--night #07060c` |
| Violet profond (sections alternées) | `--violet #2B0A33`, `--violet-2 #1a0c22` |
| Ambre : action principale, compteur, Éclats | `--amber #F6B74A` (survol `#ffcf6e`) |
| Statique turquoise : le Mur, liens secondaires | `--static #3DE0D0` |
| Néon rose : factions, boutons spoiler | `--neon #FF5FA2` |
| Feu | `--fire #FF7A2F` |
| Texte | `--ink #f3ecf6`, secondaire `--ink-2 #cdbfd6`, tertiaire `--ink-3 #a594b3` |

Chaque Strate porte sa propre paire `--a` (accent) / `--b` (fond), tirée de la palette de son époque dans le lore.

## Typographie
- Titres : Anton, toujours en italique et en capitales (comme les cartons de titre du jeu).
- Étiquettes, OSD, boutons secondaires : Barlow Condensed 600, capitales, interlettrage 0,08-0,16 em.
- Texte courant : Barlow 400, 17 px, mesure ≤ 68 caractères.

## Composants
- **OSD magnétoscope** (`.osd`) : PLAY / REW, compteur `hh:mm:ss` en chiffres tabulaires, chapitre en cours. Fond opaque dès qu'on défile.
- **Bouton jouer** (`.btn-play`) : seule action ambre de la page, présente en haut, dans l'OSD et en fin de bande.
- **Bobines** (`.reel`) : vignette entre deux rangées de perforations. Les héros pas encore prêts sont en niveaux de gris, avec la mention « Bobine à venir ».
- **Scène du Paladium** (`.picker-stage`) : canvas qui joue la planche animée du héros choisi, avec fondu entre images, par-dessus le décor du cinéma.
- **Bande de statique** : liseré turquoise en haut de chaque chapitre.
- **Spoiler** (`.spoiler`) : les actes III et IV restent flous jusqu'au clic.

## Mouvement
- Un seul moment signé : le rembobinage (1,7 s, compteur à l'envers, bande déchirée, sections qui tremblent), puis la réouverture du titre.
- Ouverture : l'illustration se met au point, le titre entre en glissant.
- Apparitions au défilement : flou et translation légers, uniquement pour ce qui est hors de l'écran au chargement.
- `prefers-reduced-motion` coupe tout et affiche le héros sur sa pose finale.

## Images : provenance
Toutes les images viennent du jeu (le dépôt du jeu, à la racine) et sont régénérées par `python tools/prep_assets.py <dossier_captures>` :
- `keyart`, `paladium`, `ferrailles`, `volta`, portraits, `nyssa_art`, `gravel_art` : `assets/ui/` du jeu.
- `lost_*` : découpes de l'illustration du titre (`title_bg.png`).
- `shot_*` : captures des bancs du jeu (`--demo --coop=1`, `--rush --demo`, `--hero=wu --supertest`, `--combotest`).
- `assets/heroes/*.webp` : planches animées des panneaux de sélection et de victoire, réduites pour le web.
