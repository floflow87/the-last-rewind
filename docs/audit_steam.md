# The Last Rewind : état des lieux avant Steam (version 0.4.0, 29 décembre 2026)

Reprend l'audit de la 0.3.4 point par point.
Méthode : relecture du code, captures de tous les menus, films de jeu, 8 Strates jouées par le robot.
Limites : personne n'a joué à la main pour ce point ; son non écouté ; rien de mesuré sur Steam Deck.

## Verdict
- Le jeu lui-même est proche d'un accès anticipé ou d'une démo.
- Trois blocages avant Steam : la musique, les droits, la version Steam elle-même (page comprise).

## Bloquants de l'audit (P0)
| # | Sujet | État | Détail |
|---|---|---|---|
| 1 | Musique | À faire (auteur du jeu) | 4 pistes : titre, combat, boss, game over. La même piste de combat sert aux 8 Strates. |
| 2 | Anglais | Fait | Environ 960 textes, sous-titres de l'intro compris. Relecture par un anglophone conseillée. |
| 3 | Difficulté | Fait | 4 niveaux. Dosage à valider en jouant. |
| 4 | Police | Fait | Livrée avec le jeu, présente dans le paquet exporté. |
| 5 | Taille des textes | Fait | Taille minimale et option « Textes agrandis ». À contrôler sur un vrai Steam Deck. |
| 6 | Prise en main | Fait | 10 leçons en jeu. |
| 7 | Vitrine d'inachevé | Fait | Duel, Bonus et En ligne retirés ; case « Au hasard » au choix du héros. |
| 8 | Version Steam | À faire | Seul `company_name` est fait. Restent : retirer la mise à jour itch et « Installer », succès, sauvegarde en ligne. |
| 9 | Droits | À faire (auteur du jeu) | Origine et licence des musiques et bruitages ; avis juridique sur Kade-Cop et Mary Poppistons. |
| 10 | IA générative | À faire | Déclaration à remplir sur la fiche Steam. |
| 11 | Confort | Fait | Vibrations, secousses, flashs, taille du texte. Vibrations à essayer sur une vraie manette. |

## Pour en faire une référence (P1)
| # | Sujet | État | Détail |
|---|---|---|---|
| 1 | Rembobinage, geste du jeu | Fait | Compétence du palier III, 150 Éclats, 2 jauges, 3 secondes en arrière. |
| 2 | Défense active | Fait | Parade : rouler vers l'ennemi quand il frappe. |
| 3 | Progression | En partie | Un arbre complet en une histoire (1 170 Éclats). L'arbre reste le même pour tous les héros. |
| 4 | Récit entre l'intro et le Cœur | À faire | L'essentiel reste dans les bobines cachées. |
| 5 | Lisibilité des combats | À faire | Personnages sombres sur décors chargés (Quartier Doré, Cœur). |
| 6 | Coop en ligne | À faire | Au minimum : Remote Play Together, annoncé sur la page. |
| 7 | Rejouabilité | En partie | Records affichés par difficulté. Ni classement, ni défi du jour. |
| 8 | Voix | À faire | Une seule banque de cris, masculine. |

## Découvert pendant ce point
1. **Boss Rush est faux.** Il place toujours Moignon et deux ennemis au même endroit, quelle que soit la Strate. Il devrait enchaîner les vrais boss.
2. **Arcade fait doublon.** Il ne change que la vie et les dégâts des ennemis, comme la difficulté.
3. **Poids.** Le paquet pèse environ 1,5 Go, surtout les planches de personnages. Lourd pour la version navigateur.
4. **Site web en retard.** Il annonce « Six époques. Six factions », dit que les Strates après Les Ferrailles sont en cours, et raconte une ancienne histoire.

## Ordre conseillé
1. Boss Rush et Arcade : ce sont des modes visibles, à réparer ou à retirer.
2. Une vraie séance de jeu par 3 à 5 personnes : difficulté, leçons, Éclats, coop, manette.
3. Musique et droits (auteur du jeu), en parallèle.
4. Lisibilité et voix féminines.
5. Récit entre les Strates.
6. Site, page Steam, bande-annonce horizontale, démo.
7. Version Steam : succès, sauvegarde en ligne, Steam Deck.
Après la sortie : branches propres à chaque héros, coop en ligne, défi du jour.

## Forces à ne pas toucher
- 8 mondes à l'identité nette, une cinquantaine d'adversaires, un boss par Strate et des duos supplémentaires.
- Présentation des boss en compte à rebours de cinéma, cinéma-refuge comme hub, retournement sur Marius, deux fins.
- 8 héros, deux tenues chacun, ULTRA très distincts, combo mortel.
