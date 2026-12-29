# The Last Rewind : audit avant Steam (version 0.3.4)

Méthode : relecture du code, capture de tous les menus, films de jeu des 8 Strates, parties complètes jouées par le robot, comparaison avec Streets of Rage 4, Shredder's Revenge, Absolum et Marvel Cosmic Invasion.
Limites : personne n'a joué à la main pour cet audit (ressenti, équilibrage et coop réelle à confirmer), le son n'a pas été écouté, aucune mesure sur Steam Deck.

## Avancement depuis l'audit
Fait : anglais complet (P0-2, sous-titres d'intro compris), difficulté (P0-3), polices livrées (P0-4), taille des textes et option « Textes agrandis » (P0-5), leçons en jeu (P0-6), menus sans entrées mortes (P0-7), `company_name` (P0-8 en partie), options de confort et vibrations (P0-11), rembobinage actif à débloquer au palier 3 de l'arbre, 2 jauges (P1-1), parade (P1-2).
Reste : musique (P0-1), version Steam (P0-8), droits (P0-9), déclaration IA (P0-10), P1-3 à P1-8, page de vente.
Correction : les records existaient déjà, contrairement à ce que disait P1-7 ; ils sont maintenant affichés par difficulté sur l'écran des Strates.

## Verdict (au moment de l'audit)
- Techniquement publiable : exécutable Windows, sauvegarde, manettes, touches modifiables.
- Commercialement non : musique, langue, difficulté, police, prise en main et page de vente manquent.

## P0 : bloquant pour Steam
| # | Manque | Constat |
|---|---|---|
| 1 | Musique | 4 pistes en tout. Les 8 `world.json` utilisent `map1` ; un seul thème pour tous les boss. |
| 2 | Anglais | Textes français écrits en dur, aucun système de traduction, intertitres incrustés dans la vidéo d'intro. |
| 3 | Difficulté | Aucun réglage. Rien pour débuter, rien pour les experts. |
| 4 | Police | Aucune police livrée : `SystemFont` demande Anton, Impact, Bahnschrift. Rendu différent selon la machine (vu ici : remplacement par Inter). |
| 5 | Taille des textes | Beaucoup de textes à 5 et 6 unités (cadratin de 10 à 12 px en 1280x720, lettres plus petites). Valve exige 9 px de haut au minimum sur Steam Deck et conseille 12. |
| 6 | Prise en main | Pas de tutoriel ; l'aide des touches est coupée par défaut. |
| 7 | Vitrine d'inachevé | DUEL, BONUS, EN LIGNE grisés ; 9e case vide ; « Walker arrive bientôt ». |
| 8 | Version Steam | Retirer la recherche de mise à jour itch et INSTALLER LE JEU ; ajouter succès, sauvegarde en ligne, `company_name`. |
| 9 | Droits | Origine et licence des musiques, bruitages et cris non notées. Kade-Cop et Mary Poppistons : ressemblances à faire valider par un juriste. |
| 10 | IA générative | Images et vidéos vues par le joueur : déclaration obligatoire sur la fiche Steam. |
| 11 | Confort | Pas de réglage des flashs, des secousses, de la taille du texte ni des sous-titres ; pas de vibration manette. |

## P1 : ce qui sépare un bon jeu d'une référence
1. **Le rembobinage doit être LE geste du jeu.** Aujourd'hui : une fois par Strate, sur la dernière vie, contre des Éclats.
2. **Défense active** : roulade seulement. Ni parade ni contre.
3. **Choix de progression** : un arbre commun et linéaire. Il faut des embranchements propres à chaque héros.
4. **Récit** : très fort à l'intro et au Cœur, peu présent entre les deux ; l'essentiel est dans des bobines cachées.
5. **Lisibilité** : personnages sombres sur décors très détaillés (Quartier Doré, Cœur) ; combats collés au bord de l'écran.
6. **Coop en ligne** : absente, présente chez les trois concurrents récents. À défaut, Remote Play Together et une mention claire.
7. **Rejouabilité** : rangs S/A déjà là, records conservés mais pas de classement, pas de défi du jour.
8. **Voix** : une seule banque de cris, masculine, utilisée aussi pour presque toutes les ennemies.

## P2 : finitions
- « HITS » et « GO » en anglais au milieu du français.
- README : 7 Strates ; site : « Six époques. Six factions » ; jeu : 8 mondes. À aligner.
- Description interne du projet : encore « Nyssa des Sables, Monde 1 ».
- Écran des Strates : beaucoup de vide autour de la bobine.

## Forces à ne pas toucher
- 8 mondes à l'identité nette, une cinquantaine d'adversaires, un boss par Strate et des duos supplémentaires.
- Présentation des boss en compte à rebours de cinéma, cinéma-refuge comme hub, retournement sur Marius, deux fins.
- 8 héros, deux tenues chacun, ULTRA très distincts, combo mortel.

## Ordre conseillé
1. Police, tailles, menus propres, options de confort, vibration.
2. Difficulté et tutoriel dans les Ferrailles.
3. Traduction : extraire les textes, livrer l'anglais.
4. Musique : au moins un thème par Strate et trois thèmes de boss.
5. Rembobinage actif et parade.
6. Tests avec de vrais joueurs, puis page Steam et démo, puis Next Fest, puis sortie.
