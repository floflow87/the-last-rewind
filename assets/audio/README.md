# Audio

Dépose ici les sons du jeu. Godot ne lit que les fichiers qui sont dans le projet.

- `music/` : musiques (OGG Vorbis de préférence, en boucle : une par Strate, menu, boss, Paladium).
- `sfx/` : bruitages courts (WAV 16 bits ou OGG) : coups, impacts, pas, éclats, interface.

Noms de fichiers en minuscules, sans espace ni accent (`impact_lourd.wav`, `strate_ferrailles.ogg`).
Un fichier de plus de 50 Mo demande Git LFS.

Bruitages reconnus à leur nom (n'importe où dans `sfx/`, majuscules, espaces et accents tolérés) :

| Nom contient | Joué quand |
|---|---|
| `shotgun` | chaque coup de fusil de Walker (sa Salve) |
| `sword` | chaque coup de sabre de Sheira (la lame fend l'air) |
| `melee` | un coup de sabre qui touche (remplace l'impact de poing) |
| `metal` | on frappe un fût en métal |
| `metal` + `casse` / `break` | le fût casse |
| `food` | on ramasse et mange de la nourriture |
| `eclat` | on ramasse un Éclat |
| `footstep` / `step` (sans `water`) | pas sur le sol (plusieurs fichiers joués en alternance) |
| `footstep` + `water` | pas dans une flaque |
