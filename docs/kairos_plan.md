# Strate 7 : LA CITÉ KAIROS (2080, le Consortium Kairos)

Style : l'affiche `assets/ui/world_kairos.png`. Béton blanc, vert acide, mur de statique turquoise. Ville propre, froide, surveillée.
Histoire : le Consortium se bâtit « une armée de légendes » (bobine « LE PENDULE »). On la voit sortir de ses cuves.
Longueur : le double des autres Strates (environ 19 000 unités, 24 vagues, un mini-boss à mi-parcours, un point de reprise).

## Parcours

| Zone | Ce qui s'y passe |
|---|---|
| 1. L'esplanade | Des drones balaient le sol d'un cône vert. Pris dedans : alarme, tir de tourelle et renforts. |
| 2. La grande serre | Arrosage acide par rangées, plantes et vitres cassables, premiers Molosses. |
| 3. Le sas | Barrières laser qui s'allument à tour de rôle ; les ennemis s'y brûlent aussi. |
| 4. Le quai du monorail | Combat à bord d'une navette ouverte lancée au-dessus de la ville ; les Voltigeurs abordent. |
| 5. Le labo des légendes | Des cuves libèrent des ennemis de la Cité (aucun ennemi ni boss d'un autre monde). Cuves cassables avant l'ouverture. |
| 6. Mini-boss | Deux Exos en même temps, avec le pont roulant du labo qui lâche des caisses. Point de reprise. |
| 7. La colonne | Montée en pesanteur faible : sauts très hauts, plateformes flottantes. |
| 8. Les archives du temps | Vitrines ; des failles relèvent les ennemis battus en plein combat. |
| 9. Le réacteur | Passerelles au-dessus du vide, décharges annoncées au sol, tapis roulants qui repoussent. |
| 10. La passerelle | En plein ciel : des dalles de lumière s'éteignent après un préavis. Une chute coûte une vie. |
| 11. L'antichambre | Vague finale : un ennemi de chaque sorte. |
| 12. La salle du Pendule | Boss. L'énorme balancier traverse l'arène et sert de danger. |

## Ennemis (8 au lieu de 4)

- **Vigile** : bouclier d'énergie de face ; on le contourne ou on le brise.
- **Traqueur** : lame, se téléporte dans le dos après un éclair d'annonce.
- **Exo** : lourd, fonce et tire des grappes de missiles marquées au sol.
- **Rapace** (drone) : tire au laser en vol. Il peut aussi plonger, attraper le héros dans ses serres, l'emporter en l'air et le lâcher
  au milieu d'un autre groupe d'ennemis. On se libère en martelant les touches, ou un allié l'abat ; un coup sauté le fait tomber.
- **Tireur** (nouveau) : reste loin, visée laser visible avant le tir, recule si on approche.
- **Molosse** (nouveau) : chien robot, rapide et bas, attaque en meute et mord la jambe.
- **Laborantin** (nouveau) : lance des fioles d'acide et soigne ou réveille ses alliés ; cible prioritaire.
- **Voltigeur** (nouveau) : réacteur dorsal, attaque en piqué, lâche des mines.
- **Copies** : planches des anciens boss, teintées en vert (aucune image à produire).

## Boss : LA RÉGENTE

Dirige le Consortium. Exo-armure blanche, hallebarde en forme de balancier. Trois phases :
1. Lame et ruées, avec un écho qui refait son dernier coup une seconde plus tard.
2. Elle arrête le temps : on n'est à l'abri que dans les bulles vertes.
3. Elle rembobine une fois sa propre vie. On l'en empêche en cassant les trois relais.

## Images

Déjà faites : 21 décors, 8 objets, 16 propositions (Vigile A, Traqueur A, Exo C, Régente A retenus).

À produire (30) :
- Personnages : 4 propositions pour chacun des Tireur, Molosse, Laborantin, Voltigeur (16), et le Rapace serres ouvertes puis refermées (2).
- Décors (8) : navette du monorail, quai, archives, réacteur, antichambre, et trois sols.
- Objets (4) : vitrine, caisse du labo, bidon d'acide, mine.

Animations : 3 clips par ennemi (7 ennemis, 21 clips), 6 pour la Régente. Le Rapace est animé par le jeu.

Devis : images 36 crédits (18 à 1,5 et 12 à 0,75), animations 420 (21 clips à 12, 6 clips à 28). Total 456.

État : images et animations faites et validées (27 clips dans docs/higgsfield/anims_kairos).
- En jeu : les 8 ennemis (Vigile compris) (scripts/enemy.gd, scripts/tech.gd).
  Banc d'essai : `--world=metro --duel=guard,exo` (le premier nom est l'adversaire, les autres arrivent en renfort).
- Le niveau : tools/build_kairos.py (décor, vagues, pièges), scripts/kairos.gd (drones de surveillance, arrosage acide, barrières laser,
  caisses, pesanteur faible, failles du temps, décharges, dalles de lumière, point de reprise à la colonne, chargement des planches par étapes).
- La Régente (mini-boss, vague 16, fin du labo) : scripts/regent.gd. Une jauge : ruées, toupie, vague d'échos ; sous la moitié : bond et trois reflets.
- Les légendes des cuves (labo, vagues 13 à 15, puis une ou deux par vague) : 12 clips, 144 crédits.
  Samouraï (`samurai`, coup de haut en bas, trait d'épée qui traverse la ligne), Pistolero (`cowboy`, deux balles annoncées au sol, crosse au contact),
  Catcheur (`wrestler`, corde à linge en course, marteau et onde de choc), Astronaute (`astro`, foreuse à plusieurs touches, bond en apesanteur annoncé par un cercle).
  Banc : `--world=kairos --startx=20120 --demo --duel=samurai`.
- Ultra : les héros restent opaques (`steady()` dans scripts/player.gd) et un limiteur sur le bus « Effets » empêche les explosions d'écraser la musique (scripts/globals.gd).
- Archives : les failles relèvent deux ennemis battus. Plateformes : garde-corps de verre, ce sont des terrasses.
- Chutes (tous les mondes) : scripts/street.gd, banc `--chutes`.
- Le Patron, l'homme en blanc de la cinématique (boss final) : scripts/patron.gd. Trois jauges : LE GANTELET (ruées, salves, bonds), LES ÉCLATS (cristaux qui explosent, ondes à sauter, frappes éclair, arrêt du temps), LE COLOSSE (transformation, séismes, rayon, charges, cadran, balancier, relais et rembobinage). Banc : `--duel=patron --jauge=2|3 --coups=p_rayon,p_seisme`.
  Banc d'essai : `--world=kairos --startx=20120 --demo --duel=regent` (`--half` : deuxième acte, `--low` : troisième acte).
- Idée non faite : tapis roulants du réacteur.
