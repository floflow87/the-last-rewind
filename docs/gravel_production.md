# Sergent Gravel — fiche de production des animations

**Statut (11/12/2026) : tourné et jouable.** Les 12 vidéos sont dans `BrawlProto/docs/higgsfield/animations` (`60_gravel_…` à `71_gravel_…`), les planches dans `assets/characters/gravel/` (spec `gravel` de `tools/hd/pack_hd.py`, détourage `process_e.py … 234 419`). La course est filmée plus serrée : `"scale": 0.74` dans `gravel.json`.

Le commando est **déjà jouable dans le code**. Ses 12 coups sont écrits dans `scripts/moves.gd` (préfixe `gravel:`) et sa fiche est dans `scripts/globals.gd` (`HEROES.gravel` : 150 PV, vitesse ×0,84, carrure ×1,06).

Il ne lui manque que ses planches d'animation. Tant qu'elles n'existent pas, il est visible au Paladium avec la mention « animations en tournage », mais on ne peut pas le choisir. Le banc `--hero=gravel` le fait jouer avec les animations de Nyssa en doublure, pour tester ses coups.

## Coût

| Étape | Quantité | Prix |
|---|---|---|
| Image de référence de profil | 1 | moins de 2 crédits |
| Vidéos Seedance | 12 | environ 35 crédits chacune |
| **Total** | | **environ 420 crédits** |

Solde au 11/12/2026 : 9,5 crédits.

## Méthode (identique à Nyssa)

1. Générer une **référence de profil** :
   - plein pied, tourné vers la droite ;
   - fond violet uni `#2B0A33`, sans halo ;
   - même style que le concept `BrawlProto/docs/higgsfield/images/03_character-concept-full-body-view-fighting.png`.
2. Pour chaque vidéo :
   - partir de cette référence ;
   - caméra fixe, fond violet uni, personnage de profil vers la droite ;
   - 5 secondes, 1280×720.
3. Ranger les vidéos dans `BrawlProto/docs/higgsfield/animations` sous les noms `60_gravel_…` à `71_gravel_…`.
4. Extraire les images avec `tools/frames.ps1` (12 i/s).
5. Détourer avec `tools/hd/process_e.py` en visant une hauteur de 234 px, soit 78 px de jeu × 3.
6. Assembler avec `tools/hd/pack_hd.py` :
   - ajouter une entrée `gravel` à `SPEC` ;
   - indiquer les numéros d'images de chaque geste ;
   - les planches vont dans `assets/characters/gravel/`.
7. Passer `"ready": true` dans `HEROES.gravel`, puis caler les `anim_phases` des coups `gravel:` sur les images d'impact.

## Les 12 vidéos

Chaque ligne donne le rôle de la vidéo dans le jeu et ce qu'il faut demander.

| # | Vidéo | Planches produites | Ce que fait Gravel |
|---|---|---|---|
| 60 | marche | walk | Marche lourde et assurée, fusil à pompe tenu en travers de la poitrine. |
| 61 | attente | idle | Garde en place, respiration lente, il fait craquer sa nuque. |
| 62 | course | run | Course militaire, fusil au poing, buste penché. |
| 63 | combo-sol | atk1, atk2, atk3, finisher | Coup de crosse court, crochet du gauche, coup de genou, puis grand coup de crosse à deux mains qui balaie vers l'avant. |
| 64 | uppercut | launcher, jump, land | Uppercut à la crosse de bas en haut qui le fait décoller, petit saut, réception lourde. |
| 65 | attaque-aérienne | air_attack | En l'air, botte plongeante en diagonale vers le bas, puis chute du coude. |
| 66 | placage | slide | Placage d'épaule en pleine course, tête baissée. |
| 67 | touche-chute | hurt, airborne, knockdown, getup | Touché, projeté en arrière, chute, puis relevé en s'appuyant sur le fusil. |
| 68 | provocation | taunt | Il arme la pompe (clac-clac), lève le menton, petit rictus. |
| 69 | plongeon | dodge | Plongeon à couvert vers l'avant, roulade, il se relève accroupi. |
| 70 | barrage | super_charge, super_spin | Il épaule le fusil à pompe et tire une rafale de 4 coups vers l'avant, avec gros recul, flammes de bouche et douilles éjectées. |
| 71 | largage | superair_dive, superair_hit | Il saute très haut, retombe comme une bombe, puis frappe le sol à la crosse. La frappe crée une onde de choc. |

**Gestes communs à toutes les vidéos :** béret rouge, barbe, cartouchière en travers, treillis vert, rangers, masque à gaz à la ceinture. Il garde le fusil à pompe de la référence.
