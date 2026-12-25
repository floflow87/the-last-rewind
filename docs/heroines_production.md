# Mary Poppistons (`meca`) et Lagertha (`barbare`)

36 clips Higgsfield (`docs/higgsfield/anims_heroines`, tâches dans `docs/higgsfield/coeur_jobs.json`), planches par `tools/build_heroines.py`
(`python3 tools/build_heroines.py barbare split` refait une seule planche).

| | Mary | Lagertha |
|---|---|---|
| Vie, vitesse | 115, rapide | 170, lente |
| Taille | normale | la plus grande des Égarés |
| Coup chargé | rivet rouge | hachette lancée |
| En course | glissade sous le capot | charge du sanglier, blindée |
| Super au sol | l'Essoreuse | Tourbillon de fer |
| Super aérien | la Clé de douze | le Jugement |
| ULTRA | Le Grand Fourbi : une tornade de ferraille forme une boule qui avale les ennemis, bondit hors de l'écran, s'écrase contre la vitre et la brise | Le Drakkar : elle sonne du cor, la mer envahit la rue, une vague emporte les ennemis, elle saute à la proue de son drakkar et le dragon crache le feu sur le tas (images et vidéos Higgsfield dans docs/higgsfield/drakkar, tools/build_drakkar.py) |
| Libérée par | la Strate 5 (Jardins) | la Strate 6 (Quartier Doré) |

Coups : `scripts/moves.gd`. Projectiles et ULTRA : `scripts/heroines.gd`.
Bancs : `--play --hero=meca --coupstest` (tous les coups à la suite), `--frontheros --unlockall --shots=DIR` (écran de choix).
