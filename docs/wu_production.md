# Maître Wu Liang — fiche de production des animations

**Statut (12/12/2026) : tourné et jouable.**
- Les 15 vidéos sont dans `BrawlProto/docs/higgsfield/animations` (`75_wu_…` à `89_wu_…`) ; la référence de profil est dans `BrawlProto/docs/higgsfield/images/wu/`.
- Les planches sont dans `assets/characters/wu/` : spec `wu` de `tools/hd/pack_hd.py`, détourage `process_e.py … 216 415`, puis `align_pelvis.py` et `web_safe.py`. La course a `"scale": 0.8` dans `wu.json`.
- La vidéo d'entrée de l'écran de choix vient du salut (86) : `FLOOD=1 PAD_R=0.25 victory_panel.py … 360 12 12`. La vidéo 89 n'est pas utilisée (la caméra zoome et coupe les pieds).
- Coût réel : 584 crédits.

## Qui il est (d'après le lore)

Le maître de kung-fu des Égarés, tiré d'un **tournoi clandestin à Hong Kong, en 1974**. Il est tombé dans Ashes City au milieu d'une finale, encore en garde, persuadé qu'on lui a tendu un piège.

- **Caractère :** calme, ironique, d'une politesse exaspérante. Il salue chaque adversaire avant de le mettre au tapis.
- **Ce qui le relie au buddy movie :** il ne supporte pas le bruit des armes de Gravel et lui reproche « d'avoir besoin d'un fusil pour exister ». Gravel l'appelle « Grand-Père ».
- **Son obsession :** rentrer finir sa finale. Il garde dans sa ceinture le billet du tournoi, et c'est le souvenir qu'il refuse de perdre à chaque rembobinage.

Côté jeu, il a **110 PV**, une vitesse de **×1,12** et une carrure de **×0,98**. C'est le plus vif des Égarés : il frappe moins fort, mais beaucoup plus souvent, et ses combos s'allongent sans fin.

## Ses coups (scripts/moves.gd, préfixe `wu:`)

Mêmes touches que Nyssa et Gravel ; seuls les gestes et les réglages changent.

| Rôle | Nom | Ce qui le rend différent |
|---|---|---|
| Chaîne au sol (□ ×5) | **Poings du serpent** | Seul héros à 5 coups : poing direct, revers, pied fouetté, puis pied retourné qui frappe **aussi derrière lui** et soulève l'ennemi. |
| 5e coup | **Coup de pied volant** | Il traverse l'écran et envoie valser l'ennemi. |
| Lanceur (□ + ✕) | **Envol de la grue** | Double coup de pied montant : deux touches, il monte plus haut que les autres. |
| Attaque aérienne | **Pieds du vent** | Rafale de petits coups de pied qui garde l'ennemi en l'air. |
| ✕ en l'air après une touche | **Rebond du singe** | Relance le jongle, comme pour les autres héros. |
| ↓ + □ en l'air | **Talon de la foudre** | Coup de hache du talon : l'ennemi rebondit très haut au sol. |
| ↓ + □ au sol | **Balayage du dragon** | Balayage circulaire (devant et derrière) qui relève un ennemi à terre. |
| En course | **Coup de pied volant rasant** | Le plus long de tous les coups en course. |
| Roulade | **Pas de l'ombre** | Esquive normale. |
| Saisie | **Frappes de paume** | 3 frappes rapides, la 3e projette plus loin que les autres héros. |
| Super | **Cent poings du dragon** | Rafale de poings sur place (14 touches), puis un **dernier poing** qui projette. |
| Super aérien | **Chute du phénix** | Plongeon en piqué du pied, onde de choc à l'impact. |

**La route de combo typique :** Poings du serpent ×4 → Coup de pied volant, ou bien : Envol de la grue → Pieds du vent → Rebond du singe → Pieds du vent → Talon de la foudre → (rebond) → Balayage du dragon → Envol de la grue… Le banc `--hero=wu --combotest` monte à **23 coups** (Nyssa : 17, Gravel : 10).

## Coût de la production

| Étape | Quantité | Prix |
|---|---|---|
| Image de référence de profil | 1 | moins de 2 crédits |
| Portrait (bobine du Paladium) | 1 | moins de 2 crédits |
| Vidéos Seedance 5 s | 15 | environ 35 crédits chacune |
| **Total** | | **environ 530 crédits** |

Solde au 12/12/2026 : 1 crédit. Son portrait de bobine (`assets/ui/wu_portrait.png`) est découpé dans l'affiche du titre : la ligne « Portrait » du tableau n'est plus nécessaire.

## Méthode (identique à Gravel)

1. Générer une **référence de profil** :
   - plein pied, tourné vers la droite ;
   - fond violet uni `#2B0A33`, sans halo ;
   - même style que les autres Égarés.
2. **Son look (calqué sur l'affiche du titre, `assets/ui/title_bg.png`) :**
   - un vieux maître, crâne dégarni avec un petit chignon blanc, longue barbe et sourcils blancs broussailleux ;
   - tunique grise sans manches, ceinture de tissu rouge dont les pans flottent ;
   - pantalon large gris foncé, chaussons noirs.
3. Pour chaque vidéo :
   - partir de cette référence ;
   - caméra fixe, fond violet uni, personnage de profil vers la droite ;
   - 5 secondes, 1280×720.
4. Ranger les vidéos dans `BrawlProto/docs/higgsfield/animations` sous les noms `75_wu_…` à `89_wu_…`.
5. Extraire les images avec `tools/frames.ps1` (24 i/s pour la marche, la course et l'attente ; 12 i/s pour le reste).
6. Détourer et assembler avec `tools/hd/pack_hd.py` (entrée `wu` dans `SPEC`), puis recaler le bassin avec `tools/hd/align_pelvis.py`.
7. Passer `"ready": true` dans `HEROES.wu` (`scripts/globals.gd`), puis caler les `anim_phases` des coups `wu:` sur les images d'impact.

## Les 15 vidéos

| # | Vidéo | Planches produites | Ce que fait Wu |
|---|---|---|---|
| 75 | attente | idle | Garde du tigre, poids sur la jambe arrière, respiration lente, il lisse sa barbe. |
| 76 | marche | walk | Marche souple et silencieuse, mains en garde basse. |
| 77 | course | run | Course rasante, buste penché, bras en arrière. |
| 78 | poings | atk1, atk2, atk3 | Poing direct, revers du poing, pied fouetté à mi-hauteur. |
| 79 | pied retourné | atk4, finisher | Coup de pied retourné en rotation complète, puis coup de pied volant sauté qui file vers l'avant. |
| 80 | grue | launcher, jump, land | Double coup de pied montant en s'envolant, petit saut, réception en garde de la grue (sur une jambe). |
| 81 | pieds du vent | air_attack | En l'air, rafale de coups de pied alternés très rapides, puis coup de talon vers le bas. |
| 82 | balayage | scoop | Balayage circulaire au ras du sol, en appui sur les mains. |
| 83 | pied volant rasant | slide | Coup de pied volant à l'horizontale, le corps parallèle au sol. |
| 84 | pas de l'ombre | dodge | Pas de côté et roulade, il se relève en garde. |
| 85 | touché-chute | hurt, airborne, knockdown, getup | Touché, projeté, chute, puis relevé en kip-up (ressort des reins). |
| 86 | salut | taunt | Salut poing dans la paume, petite inclinaison, puis invitation de deux doigts. |
| 87 | cent poings | super_charge, super_spin | Il se concentre, puis enchaîne une rafale de poings tellement rapides qu'ils laissent des traînées, et finit par un poing qui projette. |
| 88 | phénix | superair_dive, superair_hit | Il saute très haut, plonge du pied comme un oiseau de proie, puis réception accroupie, une main au sol. |
| 89 | entrée et victoire | select_panel, victory_panel | De dos, il se retourne, salue et se met en garde. |

**Gestes communs à toutes les vidéos :** longue barbe blanche qui suit les mouvements, ceinture rouge qui flotte, toujours à mains nues.
