# Strate 8 : LE CŒUR (hors du temps, le Pendule)

État : monde jouable (tools/build_coeur.py, scripts/coeur.gd, coeur_foes.gd, seance.gd, monteur.gd, marius.gd). 53 images faites (44,75 crédits, docs/higgsfield/decor_coeur, objets_coeur, persos_coeur). 41 animations faites (docs/higgsfield/anims_coeur). Aucun ennemi, objet ou décor d'un autre monde.

Style : l'affiche `assets/ui/world_coeur.png`. Laiton chaud, noir profond, statique turquoise, morceaux de ville qui flottent.
Histoire : la machine est cachée derrière l'écran du Paladium (bobine 7). On traverse l'écran, puis la mémoire de Marius, jusqu'au Pendule.
Longueur : environ 14 000 unités, 18 vagues, un mini-boss, un point de reprise.

## Parcours

| Zone | Ce qui s'y passe |
|---|---|
| 1. La salle du Paladium | Marius a disparu, le projecteur tourne seul. On crève l'écran et on passe derrière. |
| 2. Le film muet | Tout passe en noir et blanc. Le film saute : l'image se fige un instant et les ennemis changent de place (sursaut annoncé). |
| 3. La pellicule | On marche sur un ruban de film géant au-dessus du vide. Des images brûlent et percent le sol. Une chute coûte une vie. |
| 4. L'atelier de l'inventeur | Établis et prototypes cassables, premiers automates. |
| 5. Le grand engrenage | Combat sur des roues dentées rapides qui entraînent tout le monde vers le fond, contre une roue à pics verticale (moitié de la vie). |
| 6. Le dimanche au cinéma | Souvenir de la fille de Marius. Couloir calme, sans combat, puis tout s'éteint. |
| 7. Mini-boss : le Monteur | Point de reprise ensuite. |
| 8. La ville renversée | La pesanteur bascule en une seule séquence (l'image pivote en perspective) : deux vagues au plafond, puis retour au sol. |
| 9. Le puits du balancier | Montée en biais autour du balancier, qui balaie la rampe à chaque battement. |
| 10. Le Cœur | Boss final, sous le Pendule. |

## Ennemis (8)

- **Figurant** : silhouette de film muet, en groupe ; avance par saccades.
- **Ouvreuse** : sa lampe éblouit et ralentit ; elle désigne une cible aux autres.
- **Automate** : bras à ressort, longue portée ; se remonte s'il n'est pas interrompu.
- **Horloger** : pose un cadran au sol où le temps ralentit.
- **Cascadeur** : acrobate, plonge et roule, difficile à coincer.
- **Opérateur** : caméra à manivelle sur l'épaule, faisceau qui brûle une ligne annoncée.
- **Bobineau** : bobine à dents qui roule en rebondissant sur les bords.
- **Contrepoids** : colosse de fonte, frappe au rythme du Pendule.

## Mini-boss : LE MONTEUR

Ciseaux géants. Il coupe l'arène en deux (la coupure est annoncée), recolle un ennemi battu et passe une scène en accéléré.

## Boss final : MARIUS KAIROS

Au Seuil, juste avant, le vieux Marius du Paladium attend le joueur et explique : l'homme derrière la porte, c'est lui, vingt ans plus tôt, resté prisonnier de la nuit de la Déchirure. Il demande qu'on l'arrête.

Trois jauges, un jeu différent à chacune, comme pour le Patron mais avec d'autres coups.
1. L'INVENTEUR : Marius, vingt ans plus jeune. Canne-balancier, ruées, engrenages lancés.
2. LE PROJECTIONNISTE : il rejoue sur l'écran les derniers coups du joueur, sous forme d'échos à esquiver.
3. LE PENDULE : il fusionne avec la machine. Balancier géant, aiguilles, sol qui se rembobine ; on frappe le Cœur entre deux battements.

Fin : le joueur choisit. REMBOBINER : la bobine 7, et l'histoire recommence. ARRÊTER LE PENDULE : une seconde fin (film en option).

## Images retenues

Figurant A, Ouvreuse B, Automate A, Horloger B, Cascadeur A, Opérateur A, Bobineau B, Contrepoids B, Monteur B, Marius et Marius fusionné.
Décors : les deux versions servent, en alternance. Écran crevé : version A. Salle du Cœur : version A.
Avant l'animation : fond des personnages à refaire en couleur unie (le magenta est sorti trop rouge ; fond vert pour l'Ouvreuse, dont l'uniforme est bordeaux).

## Devis d'origine (Higgsfield)

| Lot | Quantité | Crédits |
|---|---|---|
| Images : décors | 28 (14 en 2 versions) | 21 |
| Images : objets, pièges, projectiles | 12 | 9 |
| Images : personnages | 20 (8 ennemis, le Monteur, Marius en 2 versions) | 15 |
| Animations : 8 ennemis | 24 clips de 4 s | 288 |
| Animations : le Monteur | 5 clips | 60 |
| Animations : Marius et le Pendule | 12 clips | 144 |
| **Total** | 60 images, 41 clips | **537** |

Option : film de la seconde fin, 20 s en 720p, 140 crédits (2 clips de 10 s). Prévoir environ 10 % de plus pour les reprises.

# Ensuite : l'ultra de Maître Bu et les deux Égarés manquants

## Ultra de Bu : LE COUP DU VIDE (remplace Le Souffle des Neuf Dragons)

Plus de dragons ni d'aura. Bu salue et ferme les yeux. Le décor devient une feuille de papier de riz, les ennemis des silhouettes d'encre.
Il disparaît : de grands coups de pinceau noirs traversent l'écran, un par ennemi. Il réapparaît de dos, lisse sa barbe. Un temps.
Un sceau rouge s'imprime et tout le monde tombe d'un coup. La musique ne change pas de volume, Bu reste opaque.
Devis : 2 clips (24) et 4 images de pinceau, papier et sceau (3), soit 27 crédits.

## Mary Poppistons (la Mécano) et Lagertha (la Barbare)

Tailles en jeu : Mary 75 unités, Walker 78, Lagertha 93 (plus grande et plus impressionnante que Mary).

Comme Bu et Kade-Cop : toutes les animations d'un héros, l'entrée, le renfort et l'ultra.
Devis par héros : 2 images de référence (2) et 18 clips de 4 s (216), soit 218. Les deux : 436 crédits.
- Mécano (se débloque après les Jardins) : clé à molette, gadgets. Ultra : elle assemble une machine à partir des débris du décor.
- Barbare (se débloque après le Quartier Doré) : hache à deux mains, charge. Ultra : elle fend le sol d'un seul coup de hache.

## Décor vivant et boss (dernière passe)
- `scripts/vie.gd`, `tools/build_coeur_vie.py` : les engrenages peints tournent, les débris flottent, l'énergie court dans les fils, les rideaux ondulent, cheminées, vapeur, projecteurs.
- Marius : dévoilement (décompte de cinéma en ombre chinoise), plus de vie et moins de répit, appel de sbires à chaque acte, flèches du ciel dessinées par Higgsfield.

## Dévoilement des boss et tourbillons (tous les mondes)
- `scripts/entree.gd` : la même entrée pour les dix boss (noir, projecteur et décompte 3-2-1, pose, nom, barre qui se remplit, réplique).
  Couleur, pose et réplique de chacun dans `CAST`. Une fois par partie, attaque = passer. Banc : `--sansintro`.
- `scripts/vortex.gd` : portail du Pendule, colonnes du réacteur, cœurs d'or et écrans crevés tournent ; ils s'emballent pendant un dévoilement.

## Les fonds respirent (mondes 1 à 7)
- `scripts/souffle.gd` : nuages qui glissent, rideau d'énergie, fenêtres qui s'éteignent, lampes, feuillages, tentures, reflets ; puis par monde
  phares et fumées (Bas-Port), circulation et panneaux (Néon), braises et soudeurs (Ferrailles), rames et tubes fatigués (Métro),
  projecteurs et porte du coffre (Quartier Doré), pétales et oiseaux (Jardins), rampes vertes et serre (Kairos).
- ULTRA de Lagertha : mer et gerbes d'écume en vidéo Higgsfield (`docs/higgsfield/drakkar/mer.mp4`, `gerbe.mp4`, `tools/build_drakkar.py eau`).
