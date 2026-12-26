# Les deux Égarés cachés : Marius Kairos et Le Muet

| | Marius Kairos (`marius`) | Le Muet (`muet`) |
|---|---|---|
| Se débloque | en choisissant la fin « arrêter le Pendule » | en ramassant les sept bobines des Strates 1 à 7 |
| Tenue 1 / 2 | long manteau / gilet et cape | noir et blanc / pellicule virée sépia |
| Super au sol | L'Engrenage : des roues dentées des deux côtés | La Bataille de tartes |
| Super aérien | Minuit pile | À cheval sur l'échelle |
| Coup chargé | Rayon du pendule | Tarte à la crème |
| ULTRA | Le Rembobinage | La Façade |

Ils n'apparaissent dans la salle des Égarés qu'une fois libérés : `Frontend.CARDS` (tous), `Frontend.roster()` (visibles),
`G.free_secret(id)` (libère et enregistre). Banc : `--unlockall`.

- Vidéos : `docs/higgsfield/anims_caches/`, identifiants dans `coeur_jobs.json` (`egares_caches`).
- Planches : `python tools/build_caches.py [marius|marius_t2|muet|muet_t2|meca|meca_t2] [anim…]`, puis `python tools/clear_trails.py marius marius_t2 muet`
  (une fois par planche), puis `python tools/build_caches.py muet_t2` : la tenue sépia recolorie la première.
- Façade, engrenage, tarte : `python tools/build_caches_fx.py`.
- Projectiles, supers, ULTRA : `scripts/caches.gd` (et le Marteau-piqueur de Mary, qui remplace l'Essoreuse). Coups : `scripts/moves.gd`.
- Traînées de frappe dessinées par le jeu, tous héros : `scripts/strike_trail.gd`, données fabriquées par `python tools/build_strike_trails.py`.
