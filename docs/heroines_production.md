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
| ULTRA | Le Grand Fourbi : une tornade de ferraille forme une boule qui avale les ennemis, bondit hors de l'écran, s'écrase contre la vitre et la brise | Fendre le Monde : un coup de hache ouvre le sol d'un bord à l'autre (à remplacer, propositions en cours) |
| Libérée par | la Strate 5 (Jardins) | la Strate 6 (Quartier Doré) |

Coups : `scripts/moves.gd`. Projectiles et ULTRA : `scripts/heroines.gd`.
Bancs : `--play --hero=meca --coupstest` (tous les coups à la suite), `--frontheros --unlockall --shots=DIR` (écran de choix).
