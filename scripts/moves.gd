class_name Moves
extends RefCounted
## DONNÉES DES COUPS (60 images = 1 seconde)
## Un coup = des données. Pour régler le feeling, modifie les chiffres ici.
##
## startup / active / recovery : images de préparation, de frappe, de récupération
## hb        : hitbox relative au personnage : x0..x1 devant lui, z0..z1 en hauteur
## hitstop   : micro-pause à l'impact (attaquant + victime)
## hitstun   : durée pendant laquelle la victime est sonnée
## launch_*  : projection (vz = vers le haut, vx = horizontal)
## juggle_vz : rebond donné à un ennemi déjà en l'air (jongle)
## next      : coup suivant de la chaîne ; cancel_from = image à partir de laquelle on peut enchaîner
## anim      : animation de Nyssa ; anim_phases = [image où la frappe commence, image où la récupération commence]

const DEFAULT := {
	"hb": [6, 36, 12, 46], "hitstop": 4, "hitstun": 20, "kb": 1.2,
	"launch_vz": 0.0, "launch_vx": 0.0, "juggle_vz": 0.0,
	"next": "", "meter": 6, "meter_cost": 0, "shake": 0.0,
	"move_vx": 0.0, "move_vz": 0.0, "friction": 0.8, "multihit": 0,
	"otg": false, "air": false, "both_sides": false, "depth_bonus": 0,
	"invuln": 0, "is_super": false, "anim": "", "anim_phases": [1, 2],
	"spike": false, "otg_vz": 0.0, "dive_vz": 0.0, "dive_vx": 0.0, "travel": 0.0, "weapon": "",
	"air_lift": 2.4,       # vitesse verticale redonnée à l'attaquant à chaque touche en l'air (suspension)
}

static var _data := {}


static func mv(s: int, a: int, r: int, dmg: int, props: Dictionary) -> Dictionary:
	var m := DEFAULT.duplicate(true)
	m["startup"] = s
	m["active"] = a
	m["recovery"] = r
	m["dmg"] = dmg
	m["cancel_from"] = s + a - 1
	for k in props:
		m[k] = props[k]
	return m


## COUPS AÉRIENS image par image : [préparation, frappe, retour], chaque pose = [planche, image, inclinaison].
## Le geste est toujours complet : on arme, on tend, on ramène, on se replie.
const J := "jump"
const A := "air_attack"
const L := "launcher"
const AIR_SEQ := {
	"wu:air_kick": [[[J, 2], [J, 1], [J, 0]], [[A, 8], [A, 9], [A, 9], [A, 8]], [[J, 0], [J, 1], [J, 2], [J, 3]]],
	"wu:rising": [[[L, 1], [L, 2], [L, 3]], [[L, 7], [L, 4], [L, 5], [L, 7], [L, 9], [L, 10]], [[L, 10], [L, 11], [J, 0], [J, 1], [J, 2], [J, 3]]],
	"nyssa:air_kick": [[[A, 0], [A, 1]], [[A, 4], [A, 2], [A, 5], [A, 9]], [[A, 3], [A, 7], [A, 8], [A, 10], [A, 0]]],
	"gravel:air_kick": [[[J, 2], [A, 5]], [[A, 0], [A, 1], [A, 2], [A, 3]], [[A, 4], [A, 5], [J, 3], [J, 4]]],
	"gravel:spike": [[[J, 2], [A, 5]], [[A, 1, 0.3], [A, 2, 0.5], [A, 3, 0.5]], [[A, 5, 0.2], [J, 3]]],
	"meca:air_kick": [[[A, 0], [A, 2], [A, 3]], [[A, 4], [A, 5], [A, 6], [A, 7], [A, 9], [A, 11]], [[A, 12], [A, 13], [A, 14], [J, 0]]],
	"barbare:air_kick": [[[A, 0], [A, 2], [A, 3]], [[A, 8], [A, 9], [A, 10], [A, 11]], [[A, 12], [A, 13], [A, 14], [A, 15], [J, 0]]],
	"barbare:spike": [[[A, 0], [A, 2], [A, 3]], [[A, 8], [A, 10], [A, 12]], [[A, 13], [A, 15], [J, 0]]],
	"marius:air_kick": [[[A, 0], [A, 2], [A, 3]], [[A, 4], [A, 5], [A, 6], [A, 7], [A, 9], [A, 11]], [[A, 12], [A, 12, -0.2], [A, 13, -0.4], [J, 0]]],
	"muet:air_kick": [[[A, 0], [A, 1], [A, 1, 0.5]], [[A, 4], [A, 6], [A, 8], [A, 10]], [[A, 12], [A, 13, -0.4], [A, 0, 0.35], [J, 0]]],
}


## Part du retour (0 à 1) à jouer avant d'enchaîner un autre coup en l'air
const AIR_BACK := 0.45


static func get_move(n: String, hero := "") -> Dictionary:
	if _data.is_empty():
		_build()
	# chaque héros a sa propre version d'un coup ("gravel:jab1"), qui garde le nom du rôle ("jab1")
	# (en coop, chacun donne le sien : sans héros précisé, c'est celui du joueur 1)
	var hk := (G.hero if hero == "" else hero) + ":" + n
	if _data.has(hk):
		return _data[hk]
	return _data[n]


static func _build() -> void:
	_data = {
		# ---------- NYSSA : chaîne au sol (cimeterres) ----------
		"jab1": mv(4, 3, 10, 4, {"next": "jab2", "kb": 0.6, "hb": [4, 52, 20, 56], "anim": "atk1", "anim_phases": [2, 4]}),
		"jab2": mv(4, 3, 11, 5, {"next": "jab3", "kb": 0.6, "hb": [4, 52, 20, 56], "anim": "atk2", "anim_phases": [2, 5]}),
		"jab3": mv(5, 3, 12, 6, {"next": "finisher", "kb": 0.7, "hb": [4, 54, 20, 56], "anim": "atk3", "anim_phases": [2, 4]}),
		"finisher": mv(8, 6, 20, 10, {
			"move_vx": 2.5, "friction": 0.85,
			"launch_vz": 4.2, "launch_vx": 6.0,
			"hitstop": 10, "shake": 5.0, "meter": 12,
			"hb": [-10, 62, 4, 60], "anim": "finisher", "anim_phases": [2, 8]}),

		# ---------- BARRE DE FER (arme ramassée, 8 coups) : plus d'allonge qu'un coup à mains nues ----------
		"bar_swing": mv(7, 5, 13, 12, {
			"next": "bar_swing2", "kb": 1.4, "hitstop": 7, "shake": 2.5, "meter": 7, "weapon": "bar",
			"hb": [0, 82, 8, 62], "anim": "atk2", "anim_phases": [2, 4]}),
		"bar_swing2": mv(8, 5, 18, 14, {
			"next": "bar_swing", "launch_vz": 3.2, "launch_vx": 5.5, "hitstop": 9, "shake": 4.0, "meter": 9, "weapon": "bar",
			"hb": [0, 86, 4, 64], "anim": "atk3", "anim_phases": [2, 4]}),

		# ---------- COUP CHARGÉ (attaque maintenue ≈ 0,7 s puis relâchée) : un sort par héros ----------
		# travel : la zone de frappe avance avec le sort (portée max en pixels)
		# Sheira : LAME DES DUNES, croissant de sable qui file au sol et fauche tout sur sa ligne
		"charge_spell": mv(9, 22, 16, 11, {
			"travel": 190.0, "multihit": 0, "kb": 1.2, "launch_vz": 3.8, "launch_vx": 4.5,
			"hitstop": 7, "shake": 4.0, "meter": 8, "depth_bonus": 6,
			"hb": [0, 190, 0, 62], "anim": "finisher", "anim_phases": [2, 8]}),

		# ---------- lanceur (attaque + saut) ----------
		"rising": mv(5, 7, 14, 8, {
			"air": true, "move_vz": 6.6, "move_vx": 1.2,
			"launch_vz": 7.0, "launch_vx": 0.6, "juggle_vz": 6.0,
			"hitstop": 6, "shake": 2.0, "meter": 8,
			"hb": [-4, 52, 0, 96], "anim": "launcher", "anim_phases": [2, 8]}),

		# ---------- aérien : toupie ----------
		"air_kick": mv(4, 9, 10, 6, {
			"air": true, "juggle_vz": 4.6, "launch_vx": 0.8, "launch_vz": 3.0,
			"hitstun": 20, "meter": 6,
			"hb": [-6, 46, -14, 44], "anim": "air_attack", "anim_phases": [1, 10]}),

		# ---------- ROUTE DE JONGLE (à la Mortal Kombat) ----------
		# ↓+J au sol : « Faucheuse » - relève un ennemi à terre (OTG) et le renvoie en l'air
		"scoop": mv(5, 6, 14, 6, {
			"otg": true, "otg_vz": 7.2, "launch_vz": 6.4, "launch_vx": 0.6, "juggle_vz": 6.6,
			"move_vx": 3.6, "friction": 0.86,
			"hitstop": 6, "shake": 2.0, "meter": 8,
			"hb": [0, 48, -4, 40], "anim": "launcher", "anim_phases": [2, 8]}),
		# ↓+J en l'air : ATTAQUE PLONGÉE - courte suspension, puis plongée en diagonale jusqu'au sol.
		# Elle frappe tout le long ; un ennemi touché rebondit (jongle) ; si rien n'est touché, impact au sol (dive_land).
		# dive_vz / dive_vx : vitesse de plongée donnée à la fin de la suspension (voir player.gd)
		"spike": mv(5, 60, 12, 8, {
			"air": true, "spike": true, "dive_vz": -6.5, "dive_vx": 3.4, "launch_vx": 0.4,
			"hitstop": 9, "shake": 4.0, "meter": 10,
			"hb": [-8, 48, -34, 36], "anim": "air_attack", "anim_phases": [2, 10]}),

		# ---------- attaque en course : glissade ----------
		"dash_slide": mv(4, 14, 14, 7, {
			"move_vx": 6.5, "friction": 0.93,
			"launch_vz": 5.0, "launch_vx": 3.0, "otg": true,
			"hitstop": 6, "shake": 2.0,
			"hb": [-4, 50, 0, 28], "anim": "slide", "anim_phases": [1, 7]}),

		# ---------- SAISIE (communs à tous les héros) ----------
		# genou / crosse : la victime reste tenue ; le 3e envoie valser
		"grab_knee": mv(0, 1, 0, 5, {"hitstop": 5, "hitstun": 26, "kb": 0.0, "meter": 6, "shake": 1.5}),
		"grab_knee3": mv(0, 1, 0, 8, {"hitstop": 9, "launch_vz": 4.6, "launch_vx": 3.4, "meter": 10, "shake": 4.0}),
		# projection : grosse chute, l'ennemi lancé renverse ceux qu'il percute
		"grab_throw": mv(0, 1, 0, 12, {"hitstop": 8, "launch_vz": 6.0, "launch_vx": 8.5, "meter": 12, "shake": 5.0}),
		"thrown_body": mv(0, 1, 0, 8, {"hitstop": 6, "launch_vz": 3.6, "launch_vx": 3.0, "meter": 4, "shake": 3.0}),

		# ---------- supers (coûtent 1 barre) ----------
		# plus puissants (dégâts ×2,5 environ, portée accrue, sans dégressivité de combo),
		# mais la jauge se remplit 2 fois moins vite (G.METER_GAIN)
		"super_spin": mv(16, 30, 20, 13, {
			"is_super": true, "super_hit": true, "meter_cost": G.METER_BAR, "invuln": 54,
			"both_sides": true, "multihit": 6, "depth_bonus": 34,
			"juggle_vz": 4.4, "launch_vz": 4.4, "launch_vx": 2.2, "kb": 2.4,
			"hitstop": 4, "shake": 3.5, "meter": 0,
			"hb": [0, 94, 0, 80], "anim": "super_spin"}),
		"super_dive": mv(10, 90, 18, 0, {
			"air": true, "is_super": true, "meter_cost": G.METER_BAR, "invuln": 70,
			"meter": 0, "hb": [0, 0, 0, 0], "anim": "superair_dive"}),
		"dive_wave": mv(0, 1, 0, 34, {
			"super_hit": true, "both_sides": true, "depth_bonus": 40, "otg": true, "small_spark": true,
			"launch_vz": 8.5, "launch_vx": 4.5,
			"hitstop": 14, "shake": 10.0, "meter": 0,
			"hb": [0, 118, -6, 54]}),
		# retombée des supers aériens de Walker et de Bu : zone serrée autour du point de chute
		# (ce qui est loin de lui n'est pas touché)
		"dive_zone": mv(0, 1, 0, 34, {
			"super_hit": true, "both_sides": true, "depth_bonus": 24, "otg": true, "small_spark": true,
			"launch_vz": 8.5, "launch_vx": 4.5,
			"hitstop": 14, "shake": 10.0, "meter": 0,
			"hb": [0, 78, -6, 54]}),

		# ================= SERGENT GRAVEL (commando, jungle 1985) =================
		# Lent mais dévastateur : moins de coups par seconde, plus de dégâts, plus de recul, plus d'allonge (le fusil).
		# Même rôle que les coups de Nyssa (mêmes touches), mais d'autres gestes et d'autres propriétés.
		# chaîne au sol : crosse, crochet, genou, puis grand coup de crosse qui envoie valser
		"gravel:jab1": mv(6, 3, 12, 6, {"next": "jab2", "kb": 0.9, "hb": [4, 60, 24, 62], "anim": "atk1", "anim_phases": [1, 3]}),
		"gravel:jab2": mv(6, 3, 13, 7, {"next": "jab3", "kb": 0.9, "hb": [4, 48, 22, 58], "anim": "atk2", "anim_phases": [2, 4]}),
		"gravel:jab3": mv(7, 4, 14, 9, {"next": "finisher", "kb": 1.0, "hitstop": 6, "hb": [2, 46, 10, 50], "anim": "atk3", "anim_phases": [1, 3]}),
		"gravel:finisher": mv(11, 6, 24, 16, {
			"move_vx": 1.6, "friction": 0.8, "launch_vz": 3.4, "launch_vx": 8.5,
			"hitstop": 14, "shake": 7.0, "meter": 14,
			"hb": [0, 70, 10, 66], "anim": "finisher", "anim_phases": [6, 9]}),
		# coup chargé : MORTIER, grenade lancée en cloche qui explose plus loin (renverse en zone)
		"gravel:charge_spell": mv(22, 4, 18, 18, {
			"launch_vz": 6.5, "launch_vx": 3.5, "both_sides": false, "depth_bonus": 18,
			"hitstop": 12, "shake": 8.0, "meter": 8,
			"hb": [74, 146, -6, 72], "anim": "finisher", "anim_phases": [6, 9]}),
		# lanceur : uppercut à la crosse (monte moins haut que Nyssa, projette plus fort)
		"gravel:rising": mv(7, 6, 18, 11, {
			"air": true, "move_vz": 5.4, "move_vx": 0.8,
			"launch_vz": 7.8, "launch_vx": 0.8, "juggle_vz": 6.4,
			"hitstop": 8, "shake": 3.0, "meter": 9,
			"hb": [-2, 50, 4, 92], "anim": "launcher", "anim_phases": [2, 5]}),
		# en l'air : botte plongeante en diagonale (au lieu de la toupie)
		"gravel:air_kick": mv(5, 10, 12, 9, {
			"air": true, "move_vz": -1.6, "move_vx": 2.6, "juggle_vz": 3.6, "launch_vx": 2.2, "launch_vz": 2.4,
			"hitstun": 22, "meter": 7, "shake": 1.5,
			"hb": [0, 48, -24, 30], "anim": "air_attack", "anim_phases": [0, 3]}),
		# ↓+attaque en l'air : chute du coude, très lourde
		"gravel:spike": mv(6, 60, 14, 12, {
			"air": true, "spike": true, "dive_vz": -7.5, "dive_vx": 2.6, "launch_vx": 0.6,
			"hitstop": 12, "shake": 6.0, "meter": 11,
			"hb": [-14, 42, -40, 30], "anim": "air_attack", "anim_phases": [5, 8]}),
		# ↓+attaque au sol : coup de rangers qui relève un ennemi à terre
		"gravel:scoop": mv(7, 6, 16, 8, {
			"otg": true, "otg_vz": 6.6, "launch_vz": 6.0, "launch_vx": 1.4, "juggle_vz": 6.0,
			"move_vx": 2.0, "friction": 0.82,
			"hitstop": 8, "shake": 3.0, "meter": 9,
			"hb": [0, 50, -4, 34], "anim": "launcher", "anim_phases": [2, 5]}),
		# en course : placage d'épaule, blindé (ne se fait pas interrompre pendant la charge)
		"gravel:dash_slide": mv(5, 14, 16, 10, {
			"move_vx": 6.0, "friction": 0.92, "invuln": 16,
			"launch_vz": 3.2, "launch_vx": 6.5, "kb": 3.0,
			"hitstop": 9, "shake": 4.0,
			"hb": [-2, 46, 6, 62], "anim": "slide", "anim_phases": [1, 6]}),
		# super au sol : SALVE DÉVASTATRICE, la rafale de fusil à pompe qui balaie l'écran devant lui
		"gravel:super_spin": mv(20, 24, 24, 12, {
			"is_super": true, "super_hit": true, "meter_cost": G.METER_BAR, "invuln": 50,
			"multihit": 4, "depth_bonus": 30,
			"launch_vz": 3.6, "launch_vx": 6.0, "juggle_vz": 3.6, "kb": 3.0,
			"hitstop": 5, "shake": 6.0, "meter": 0,
			"hb": [8, 320, 10, 70], "anim": "super_spin"}),
		# super aérien : LARGAGE, il retombe comme une bombe
		"gravel:super_dive": mv(12, 90, 20, 0, {
			"air": true, "is_super": true, "meter_cost": G.METER_BAR, "invuln": 72,
			"meter": 0, "hb": [0, 0, 0, 0], "anim": "superair_dive"}),
		"gravel:dive_wave": mv(0, 1, 0, 40, {
			"super_hit": true, "both_sides": true, "depth_bonus": 46, "otg": true, "small_spark": true,
			"launch_vz": 9.0, "launch_vx": 5.5,
			"hitstop": 16, "shake": 12.0, "meter": 0,
			"hb": [0, 136, -6, 60]}),
		# salve de piliers de feu qui suit l'impact du Largage (chaque pilier touche une fois)
		# impact de l'attaque plongée quand elle touche le sol sans avoir rien frappé : renverse autour
		"dive_land": mv(0, 1, 0, 6, {
			"both_sides": true, "depth_bonus": 12, "launch_vz": 4.5, "launch_vx": 2.4,
			"hitstop": 6, "shake": 4.0, "meter": 5, "hb": [0, 44, -6, 34]}),
		"dive_blast": mv(0, 1, 0, 8, {
			"super_hit": true, "otg": true, "launch_vz": 6.5, "launch_vx": 2.5,
			"hitstop": 3, "shake": 4.0, "meter": 0, "hb": [0, 0, 0, 0]}),

		# ================= MAÎTRE WU LIANG (kung-fu, tournoi clandestin 1974) =================
		# Le plus vif : coups très rapides et peu chers, une chaîne de 5, des jongles qui n'en finissent pas.
		# Il frappe moins fort que les autres : sa force, c'est le nombre de coups et le contrôle de l'adversaire.
		# chaîne au sol : poing direct, revers, pied fouetté, pied retourné (frappe aussi derrière lui), pied volant
		"wu:jab1": mv(4, 2, 10, 3, {"next": "jab2", "kb": 0.4, "hitstun": 18, "hb": [4, 44, 26, 60], "anim": "atk1", "anim_phases": [1, 5]}),
		"wu:jab2": mv(4, 2, 10, 3, {"next": "jab3", "kb": 0.4, "hitstun": 18, "hb": [4, 44, 26, 60], "anim": "atk2", "anim_phases": [3, 8]}),
		"wu:jab3": mv(5, 3, 11, 4, {"next": "jab4", "kb": 0.5, "hitstun": 20, "hb": [6, 54, 14, 58], "anim": "atk3", "anim_phases": [2, 5]}),
		"wu:jab4": mv(6, 4, 12, 5, {
			"next": "finisher", "both_sides": true, "kb": 0.6, "hitstun": 22, "juggle_vz": 2.4,
			"hitstop": 5, "meter": 7, "hb": [-30, 52, 12, 62], "anim": "atk4", "anim_phases": [8, 13]}),
		# 5e coup : COUP DE PIED VOLANT, il traverse l'écran et envoie valser
		"wu:finisher": mv(8, 7, 20, 9, {
			"move_vx": 5.5, "friction": 0.86, "launch_vz": 4.0, "launch_vx": 7.5,
			"hitstop": 10, "shake": 4.0, "meter": 12,
			"hb": [0, 60, 16, 64], "anim": "finisher", "anim_phases": [3, 10]}),
		# coup chargé : PAUME DU DRAGON CÉLESTE, boule d'énergie dorée qui traverse et touche plusieurs fois
		"wu:charge_spell": mv(10, 24, 14, 5, {
			"travel": 200.0, "multihit": 8, "kb": 0.8, "launch_vz": 3.0, "launch_vx": 3.0, "juggle_vz": 2.5,
			"hitstun": 26, "hitstop": 4, "shake": 3.0, "meter": 5, "depth_bonus": 4,
			"hb": [0, 200, 6, 66], "anim": "finisher", "anim_phases": [3, 10]}),
		# lanceur : ENVOL DE LA GRUE, double coup de pied montant (deux touches)
		"wu:rising": mv(4, 10, 14, 4, {
			"air": true, "move_vz": 6.4, "move_vx": 1.0, "multihit": 5, "air_lift": 0.0,
			"launch_vz": 6.8, "launch_vx": 0.4, "juggle_vz": 6.0,
			"hitstop": 3, "shake": 2.0, "meter": 8,
			"hb": [-6, 48, 0, 104], "anim": "launcher", "anim_phases": [3, 12]}),
		# en l'air : PIEDS DU VENT, rafale de coups de pied qui maintient l'ennemi en l'air
		"wu:air_kick": mv(3, 12, 9, 3, {
			"air": true, "multihit": 6, "juggle_vz": 3.4, "launch_vx": 0.5, "launch_vz": 2.0, "air_lift": 1.2,
			"hitstun": 22, "meter": 4, "hitstop": 1,
			"hb": [-4, 48, -10, 46], "anim": "air_attack", "anim_phases": [0, 15]}),
		# ↓+attaque en l'air : TALON DE LA FOUDRE, coup de hache du talon, l'ennemi rebondit très haut
		"wu:spike": mv(4, 60, 12, 7, {
			"air": true, "spike": true, "dive_vz": -7.0, "dive_vx": 3.8, "launch_vx": 0.4,
			"hitstop": 10, "shake": 4.5, "meter": 10,
			"hb": [-4, 44, -36, 34], "anim": "spike", "anim_phases": [3, 10]}),
		# ↓+attaque au sol : BALAYAGE DU DRAGON, relève un ennemi à terre et le renvoie dans les airs
		"wu:scoop": mv(4, 6, 12, 5, {
			"otg": true, "otg_vz": 7.6, "launch_vz": 6.8, "launch_vx": 0.4, "juggle_vz": 7.0,
			"move_vx": 3.0, "friction": 0.86, "both_sides": true,
			"hitstop": 6, "shake": 2.0, "meter": 8,
			"hb": [-20, 50, -4, 26], "anim": "scoop", "anim_phases": [1, 12]}),
		# en course : COUP DE PIED VOLANT rasant, très long
		"wu:dash_slide": mv(4, 16, 12, 6, {
			"move_vx": 7.5, "friction": 0.92, "launch_vz": 4.6, "launch_vx": 5.0, "kb": 2.0,
			"hitstop": 7, "shake": 2.5,
			"hb": [0, 50, 14, 58], "anim": "slide", "anim_phases": [1, 11]}),
		# super au sol : CENT POINGS DU DRAGON, rafale de poings sur place (beaucoup de petites touches), dernier coup qui projette
		"wu:super_spin": mv(12, 42, 18, 5, {
			"is_super": true, "super_hit": true, "meter_cost": G.METER_BAR, "invuln": 60,
			"multihit": 3, "depth_bonus": 28,
			"juggle_vz": 1.6, "launch_vz": 1.6, "launch_vx": 0.8, "kb": 0.6,
			"hitstop": 2, "shake": 2.0, "meter": 0,
			"hb": [0, 78, 8, 72], "anim": "super_spin"}),
		"wu:super_finish": mv(0, 1, 0, 14, {
			"super_hit": true, "launch_vz": 5.0, "launch_vx": 9.0, "hitstop": 12, "shake": 6.0, "meter": 0,
			"hb": [0, 84, 8, 72]}),
		# super aérien : CHUTE DU PHÉNIX, plongeon en piqué du pied, onde de feu doré à l'impact
		"wu:super_dive": mv(8, 90, 16, 0, {
			"air": true, "is_super": true, "meter_cost": G.METER_BAR, "invuln": 66,
			"meter": 0, "hb": [0, 0, 0, 0], "anim": "superair_dive"}),
		"wu:dive_wave": mv(0, 1, 0, 30, {
			"super_hit": true, "both_sides": true, "depth_bonus": 40, "otg": true, "small_spark": true,
			"launch_vz": 9.5, "launch_vx": 3.5,
			"hitstop": 14, "shake": 9.0, "meter": 0,
			"hb": [0, 110, -6, 56]}),
		# saisie : frappes de paume (rapides), la 3e envoie valser
		"wu:grab_knee": mv(0, 1, 0, 4, {"hitstop": 4, "hitstun": 24, "kb": 0.0, "meter": 6, "shake": 1.2}),
		"wu:grab_knee3": mv(0, 1, 0, 7, {"hitstop": 9, "launch_vz": 4.0, "launch_vx": 5.0, "meter": 10, "shake": 4.0}),

		# ================= KADE-COP, LE FLIC MACHINE (cyborg, mégapole de 2090) =================
		# Lourd et méthodique : il encaisse (armure), il immobilise (décharges qui paralysent), il frappe loin (pistolet).
		# Moins de coups que Bu, moins de dégâts bruts que Walker, mais des hitstuns longs qui tiennent les foules.
		# chaîne au sol : matraque électrique, revers de matraque, poing-piston, puis décharge de la matraque qui projette
		"flic:jab1": mv(5, 3, 11, 5, {"next": "jab2", "kb": 0.7, "hitstun": 22, "hb": [4, 54, 22, 62], "anim": "atk1", "anim_phases": [8, 16]}),
		"flic:jab2": mv(5, 3, 12, 5, {"next": "jab3", "kb": 0.7, "hitstun": 22, "hb": [4, 54, 22, 62], "anim": "atk2", "anim_phases": [6, 16]}),
		"flic:jab3": mv(7, 4, 14, 8, {"next": "finisher", "kb": 1.2, "hitstun": 26, "hitstop": 7, "hb": [4, 50, 16, 60], "anim": "atk3", "anim_phases": [4, 10]}),
		"flic:finisher": mv(10, 6, 22, 13, {
			"move_vx": 1.2, "friction": 0.82, "launch_vz": 3.0, "launch_vx": 7.5, "depth_bonus": 10,
			"hitstop": 13, "shake": 5.0, "meter": 13,
			"hb": [0, 66, 10, 66], "anim": "finisher", "anim_phases": [20, 36]}),
		# coup chargé : SOMMATION, tir paralysant de l'Arbitre (son pistolet) qui traverse la rue
		"flic:charge_spell": mv(14, 18, 16, 9, {
			"travel": 300.0, "kb": 0.3, "hitstun": 70, "hitstop": 6, "shake": 2.5, "meter": 6, "depth_bonus": 6,
			"hb": [10, 300, 20, 60], "anim": "shoot", "anim_phases": [20, 26]}),
		# lanceur : UPPERCUT HYDRAULIQUE, le bras-piston qui soulève (il ne décolle presque pas)
		"flic:rising": mv(7, 6, 16, 10, {
			"air": true, "move_vz": 4.6, "move_vx": 0.6,
			"launch_vz": 7.6, "launch_vx": 0.6, "juggle_vz": 6.6,
			"hitstop": 9, "shake": 3.5, "meter": 9,
			"hb": [-2, 50, 4, 92], "anim": "launcher", "anim_phases": [6, 14]}),
		# en l'air : SEMELLE DE SERVICE, coup de pied sauté talon en avant
		"flic:air_kick": mv(5, 10, 12, 8, {
			"air": true, "move_vz": -1.2, "move_vx": 2.2, "juggle_vz": 3.8, "launch_vx": 2.0, "launch_vz": 2.6,
			"hitstun": 24, "meter": 7, "shake": 1.8,
			"hb": [0, 46, -20, 34], "anim": "air_attack", "anim_phases": [6, 14]}),
		# ↓+attaque en l'air : ATTERRISSAGE FORCÉ, il plonge les deux poings joints
		"flic:spike": mv(6, 60, 14, 11, {
			"air": true, "spike": true, "dive_vz": -8.0, "dive_vx": 2.2, "launch_vx": 0.5,
			"hitstop": 12, "shake": 6.0, "meter": 11,
			"hb": [-12, 42, -40, 30], "anim": "air_attack", "anim_phases": [6, 14]}),
		# ↓+attaque au sol : INTERPELLATION, il relève par le col un ennemi à terre
		"flic:scoop": mv(6, 6, 15, 7, {
			"otg": true, "otg_vz": 6.8, "launch_vz": 6.2, "launch_vx": 1.0, "juggle_vz": 6.2,
			"move_vx": 1.6, "friction": 0.82,
			"hitstop": 8, "shake": 2.5, "meter": 9,
			"hb": [0, 48, -4, 34], "anim": "launcher", "anim_phases": [6, 14]}),
		# en course : CHARGE ANTI-ÉMEUTE, bouclier en avant, blindé
		"flic:dash_slide": mv(5, 16, 16, 9, {
			"move_vx": 5.6, "friction": 0.92, "invuln": 18, "multihit": 6,
			"launch_vz": 2.6, "launch_vx": 6.0, "kb": 3.0,
			"hitstop": 8, "shake": 4.0,
			"hb": [-2, 48, 6, 66], "anim": "slide", "anim_phases": [2, 28]}),
		# super au sol : TOLÉRANCE ZÉRO, décharge électrique tout autour de lui (paralyse puis projette)
		"flic:super_spin": mv(14, 36, 20, 6, {
			"is_super": true, "super_hit": true, "meter_cost": G.METER_BAR, "invuln": 56,
			"multihit": 6, "both_sides": true, "depth_bonus": 34,
			"juggle_vz": 2.0, "launch_vz": 2.0, "launch_vx": 1.0, "kb": 0.4, "hitstun": 30,
			"hitstop": 3, "shake": 3.0, "meter": 0,
			"hb": [-120, 120, 8, 72], "anim": "super_spin"}),
		"flic:super_finish": mv(0, 1, 0, 16, {
			"super_hit": true, "both_sides": true, "depth_bonus": 34, "launch_vz": 6.0, "launch_vx": 7.0,
			"hitstop": 14, "shake": 8.0, "meter": 0, "hb": [-130, 130, 8, 72]}),
		# super aérien : DESCENTE DE POLICE, rétrofusées coupées, il retombe comme un bloc
		"flic:super_dive": mv(12, 90, 20, 0, {
			"air": true, "is_super": true, "meter_cost": G.METER_BAR, "invuln": 70,
			"meter": 0, "hb": [0, 0, 0, 0], "anim": "superair_dive"}),
		"flic:dive_wave": mv(0, 1, 0, 36, {
			"super_hit": true, "both_sides": true, "depth_bonus": 44, "otg": true, "small_spark": true,
			"launch_vz": 8.5, "launch_vx": 5.0,
			"hitstop": 15, "shake": 11.0, "meter": 0,
			"hb": [0, 128, -6, 60]}),
		# saisie : coups de poing-piston, le 3e projette
		"flic:grab_knee": mv(0, 1, 0, 6, {"hitstop": 6, "hitstun": 26, "kb": 0.0, "meter": 6, "shake": 2.0}),
		"flic:grab_knee3": mv(0, 1, 0, 10, {"hitstop": 11, "launch_vz": 3.6, "launch_vx": 6.5, "meter": 10, "shake": 5.0}),

		# ================= MARY POPPISTONS, LA MÉCANO (agent secret des années 90) =================
		# Vive et maligne : crochet, clé, botte, puis un coup de batte ; pistolet à rivets à distance.
		"meca:jab1": mv(3, 3, 8, 4, {"next": "jab2", "kb": 0.6, "hitstun": 17, "hb": [4, 48, 24, 62], "anim": "atk1", "anim_phases": [3, 8]}),
		"meca:jab2": mv(5, 4, 9, 6, {"next": "jab3", "kb": 0.8, "hitstun": 19, "hb": [4, 70, 22, 62], "anim": "atk2", "anim_phases": [6, 11]}),
		"meca:jab3": mv(5, 4, 11, 7, {"next": "finisher", "kb": 1.4, "hitstun": 22, "hitstop": 6, "hb": [4, 66, 24, 70], "anim": "atk3", "anim_phases": [4, 9]}),
		"meca:finisher": mv(9, 5, 19, 13, {
			"move_vx": 1.5, "friction": 0.84, "launch_vz": 3.4, "launch_vx": 8.0, "depth_bonus": 12, "both_sides": true,
			"hitstop": 12, "shake": 5.0, "meter": 12,
			"hb": [-30, 74, 14, 72], "anim": "finisher", "anim_phases": [7, 12]}),
		# coup chargé : RIVET ROUGE, tiré au pistolet à rivets
		"meca:charge_spell": mv(13, 14, 15, 11, {
			"travel": 290.0, "kb": 2.0, "hitstun": 34, "hitstop": 6, "shake": 2.5, "meter": 6, "depth_bonus": 6,
			"hb": [10, 300, 28, 70], "anim": "shoot", "anim_phases": [11, 16]}),
		"meca:rising": mv(5, 6, 14, 9, {
			"air": true, "move_vz": 5.8, "move_vx": 0.7, "launch_vz": 7.6, "launch_vx": 0.6, "juggle_vz": 6.4,
			"hitstop": 8, "shake": 3.0, "meter": 9,
			"hb": [-4, 56, 4, 104], "anim": "launcher", "anim_phases": [7, 12]}),
		"meca:air_kick": mv(4, 9, 11, 7, {
			"air": true, "move_vz": -0.8, "move_vx": 2.2, "juggle_vz": 3.8, "launch_vx": 2.0, "launch_vz": 2.6,
			"hitstun": 22, "meter": 7, "shake": 1.5,
			"hb": [0, 72, -10, 50], "anim": "air_attack", "anim_phases": [4, 11]}),
		"meca:spike": mv(5, 60, 12, 10, {
			"air": true, "spike": true, "dive_vz": -8.4, "dive_vx": 2.4, "launch_vx": 0.5,
			"hitstop": 11, "shake": 5.0, "meter": 11,
			"hb": [-10, 62, -30, 40], "anim": "air_attack", "anim_phases": [4, 11]}),
		"meca:scoop": mv(5, 6, 14, 7, {
			"otg": true, "otg_vz": 6.8, "launch_vz": 6.2, "launch_vx": 1.0, "juggle_vz": 6.2, "move_vx": 1.6, "friction": 0.82,
			"hitstop": 8, "shake": 2.5, "meter": 9,
			"hb": [0, 54, -4, 38], "anim": "launcher", "anim_phases": [7, 12]}),
		# en course : GLISSADE SOUS LE CAPOT
		"meca:dash_slide": mv(3, 16, 14, 8, {
			"move_vx": 6.6, "friction": 0.94, "invuln": 16, "launch_vz": 4.2, "launch_vx": 3.0, "otg": true,
			"hitstop": 7, "shake": 2.5,
			"hb": [-10, 66, 0, 34], "anim": "slide", "anim_phases": [2, 28]}),
		# super au sol : LE MARTEAU-PIQUEUR à vapeur, elle ouvre la rue ; les gravats jaillissent des deux côtés
		"meca:super_spin": mv(16, 48, 24, 6, {
			"is_super": true, "super_hit": true, "meter_cost": G.METER_BAR, "invuln": 70,
			"multihit": 8, "both_sides": true, "depth_bonus": 34, "otg": true, "otg_vz": 2.4, "juggle_vz": 2.2, "launch_vz": 2.4, "launch_vx": 0.4, "kb": 0.2, "hitstun": 28,
			"hitstop": 3, "shake": 4.0, "meter": 0,
			"hb": [-118, 118, -4, 82], "anim": "super_spin"}),
		"meca:super_finish": mv(0, 1, 0, 15, {
			"super_hit": true, "both_sides": true, "depth_bonus": 38, "otg": true, "launch_vz": 7.8, "launch_vx": 5.5,
			"hitstop": 13, "shake": 10.0, "meter": 0, "hb": [-140, 140, -4, 82]}),
		# super aérien : LA CLÉ DE DOUZE, plongeon la clé en avant
		"meca:super_dive": mv(10, 90, 20, 0, {
			"air": true, "is_super": true, "meter_cost": G.METER_BAR, "invuln": 70,
			"meter": 0, "hb": [0, 0, 0, 0], "anim": "superair_dive"}),
		"meca:dive_wave": mv(0, 1, 0, 33, {
			"super_hit": true, "both_sides": true, "depth_bonus": 40, "otg": true, "small_spark": true,
			"launch_vz": 8.5, "launch_vx": 4.5, "hitstop": 14, "shake": 10.0, "meter": 0, "hb": [0, 118, -6, 60]}),
		"meca:grab_knee": mv(0, 1, 0, 5, {"hitstop": 5, "hitstun": 26, "kb": 0.0, "meter": 6, "shake": 1.5}),
		"meca:grab_knee3": mv(0, 1, 0, 9, {"hitstop": 10, "launch_vz": 3.8, "launch_vx": 5.5, "meter": 10, "shake": 4.0}),

		# ================= LAGERTHA, LA BARBARE (une ère de magie et d'acier) =================
		# La plus grande des Égarés : lente à partir, mais sa hache couvre presque la moitié de l'écran et rien ne l'arrête.
		"barbare:jab1": mv(6, 4, 12, 7, {"next": "jab2", "kb": 1.2, "hitstun": 21, "hb": [4, 96, 24, 74], "anim": "atk1", "anim_phases": [3, 9]}),
		"barbare:jab2": mv(8, 5, 14, 9, {"next": "jab3", "kb": 1.4, "hitstun": 23, "hitstop": 7, "depth_bonus": 8, "hb": [-10, 98, 20, 78], "anim": "atk2", "anim_phases": [7, 13]}),
		"barbare:jab3": mv(6, 5, 13, 10, {"next": "finisher", "move_vx": 2.6, "friction": 0.86, "kb": 1.6, "hitstun": 26, "hitstop": 8, "shake": 3.0, "hb": [0, 62, 14, 78], "anim": "atk3", "anim_phases": [4, 10]}),
		"barbare:finisher": mv(13, 6, 26, 18, {
			"move_vx": 1.0, "friction": 0.82, "launch_vz": 4.6, "launch_vx": 6.5, "depth_bonus": 14, "otg": true,
			"hitstop": 15, "shake": 8.0, "meter": 14,
			"hb": [4, 104, 0, 90], "anim": "finisher", "anim_phases": [10, 14]}),
		# coup chargé : HACHETTE, lancée à tour de bras
		"barbare:charge_spell": mv(17, 20, 18, 13, {
			"travel": 280.0, "kb": 2.4, "hitstun": 30, "hitstop": 8, "shake": 3.5, "meter": 6, "depth_bonus": 8,
			"hb": [10, 290, 24, 84], "anim": "shoot", "anim_phases": [13, 20]}),
		"barbare:rising": mv(9, 7, 20, 13, {
			"air": true, "move_vz": 4.4, "move_vx": 0.6, "launch_vz": 8.0, "launch_vx": 0.8, "juggle_vz": 6.6,
			"hitstop": 11, "shake": 4.5, "meter": 10, "depth_bonus": 8,
			"hb": [-14, 82, 4, 120], "anim": "launcher", "anim_phases": [9, 15]}),
		"barbare:air_kick": mv(6, 10, 13, 10, {
			"air": true, "move_vz": -0.8, "move_vx": 1.8, "juggle_vz": 3.8, "launch_vx": 2.4, "launch_vz": 2.8,
			"hitstun": 26, "meter": 7, "shake": 2.5,
			"hb": [0, 92, -16, 56], "anim": "air_attack", "anim_phases": [4, 12]}),
		"barbare:spike": mv(7, 60, 16, 14, {
			"air": true, "spike": true, "dive_vz": -8.2, "dive_vx": 2.0, "launch_vx": 0.6,
			"hitstop": 14, "shake": 7.0, "meter": 11,
			"hb": [-10, 84, -34, 44], "anim": "air_attack", "anim_phases": [4, 12]}),
		"barbare:scoop": mv(8, 7, 18, 10, {
			"otg": true, "otg_vz": 7.0, "launch_vz": 6.4, "launch_vx": 1.0, "juggle_vz": 6.2, "move_vx": 1.4, "friction": 0.82,
			"hitstop": 10, "shake": 3.0, "meter": 9,
			"hb": [0, 80, -4, 46], "anim": "launcher", "anim_phases": [9, 15]}),
		# en course : CHARGE DU SANGLIER, l'épaule en avant, blindée
		"barbare:dash_slide": mv(4, 20, 16, 12, {
			"move_vx": 6.0, "friction": 0.95, "invuln": 22, "multihit": 7, "launch_vz": 3.4, "launch_vx": 7.0, "kb": 3.4,
			"hitstop": 9, "shake": 5.0,
			"hb": [-4, 58, 6, 80], "anim": "slide", "anim_phases": [2, 28]}),
		# super au sol : TOURBILLON DE FER
		"barbare:super_spin": mv(16, 42, 22, 8, {
			"is_super": true, "super_hit": true, "meter_cost": G.METER_BAR, "invuln": 62,
			"multihit": 7, "both_sides": true, "depth_bonus": 38, "juggle_vz": 2.2, "launch_vz": 2.2, "launch_vx": 1.0, "kb": 0.4, "hitstun": 30,
			"hitstop": 4, "shake": 4.0, "meter": 0, "move_vx": 1.0, "friction": 0.98,
			"hb": [-116, 116, 6, 92], "anim": "super_spin"}),
		"barbare:super_finish": mv(0, 1, 0, 20, {
			"super_hit": true, "both_sides": true, "depth_bonus": 40, "launch_vz": 6.6, "launch_vx": 8.0,
			"hitstop": 15, "shake": 10.0, "meter": 0, "hb": [-126, 126, 6, 92]}),
		# super aérien : LE JUGEMENT, elle retombe la hache la première
		"barbare:super_dive": mv(12, 90, 22, 0, {
			"air": true, "is_super": true, "meter_cost": G.METER_BAR, "invuln": 72,
			"meter": 0, "hb": [0, 0, 0, 0], "anim": "superair_dive"}),
		"barbare:dive_wave": mv(0, 1, 0, 40, {
			"super_hit": true, "both_sides": true, "depth_bonus": 46, "otg": true, "small_spark": true,
			"launch_vz": 8.8, "launch_vx": 5.5, "hitstop": 16, "shake": 13.0, "meter": 0, "hb": [0, 140, -6, 64]}),
		"barbare:grab_knee": mv(0, 1, 0, 8, {"hitstop": 7, "hitstun": 28, "kb": 0.0, "meter": 6, "shake": 2.5}),
		"barbare:grab_knee3": mv(0, 1, 0, 13, {"hitstop": 12, "launch_vz": 4.0, "launch_vx": 7.5, "meter": 10, "shake": 6.0}),

		# ================= MARIUS KAIROS (caché : fin « arrêter le pendule ») =================
		# La plus longue allonge des Égarés : sa canne-pendule touche de loin, mais chaque coup se paie en retour.
		"marius:jab1": mv(5, 4, 10, 6, {"next": "jab2", "kb": 0.9, "hitstun": 19, "hb": [6, 102, 34, 74], "anim": "atk1", "anim_phases": [4, 9]}),
		"marius:jab2": mv(5, 4, 11, 7, {"next": "jab3", "kb": 1.0, "hitstun": 21, "hb": [6, 102, 34, 74], "anim": "atk2", "anim_phases": [4, 10]}),
		"marius:jab3": mv(6, 4, 12, 8, {"next": "finisher", "move_vx": 2.0, "friction": 0.85, "kb": 1.4, "hitstun": 24, "hitstop": 7, "shake": 2.0, "hb": [0, 60, 24, 72], "anim": "atk3", "anim_phases": [3, 9]}),
		"marius:finisher": mv(13, 6, 22, 16, {
			"launch_vz": 4.4, "launch_vx": 6.4, "depth_bonus": 14, "otg": true,
			"hitstop": 14, "shake": 7.0, "meter": 13,
			"hb": [-6, 96, 0, 92], "anim": "finisher", "anim_phases": [11, 16]}),
		# coup chargé : RAYON DU PENDULE, il traverse toute la file
		"marius:charge_spell": mv(15, 16, 17, 12, {
			"travel": 300.0, "kb": 0.6, "hitstun": 46, "hitstop": 7, "shake": 3.0, "meter": 6, "depth_bonus": 6,
			"hb": [10, 310, 30, 80], "anim": "shoot", "anim_phases": [12, 18]}),
		"marius:rising": mv(7, 7, 17, 11, {
			"air": true, "move_vz": 5.0, "move_vx": 0.6, "launch_vz": 7.8, "launch_vx": 0.7, "juggle_vz": 6.5,
			"hitstop": 10, "shake": 3.5, "meter": 9, "depth_bonus": 6,
			"hb": [-8, 72, 4, 116], "anim": "launcher", "anim_phases": [7, 12]}),
		"marius:air_kick": mv(5, 9, 12, 8, {
			"air": true, "move_vz": -0.8, "move_vx": 1.8, "juggle_vz": 3.8, "launch_vx": 2.2, "launch_vz": 2.7,
			"hitstun": 24, "meter": 7, "shake": 2.0,
			"hb": [0, 90, -14, 58], "anim": "air_attack", "anim_phases": [5, 11]}),
		"marius:spike": mv(6, 60, 14, 12, {
			"air": true, "spike": true, "dive_vz": -8.2, "dive_vx": 2.2, "launch_vx": 0.6,
			"hitstop": 12, "shake": 6.0, "meter": 11,
			"hb": [-10, 82, -32, 42], "anim": "air_attack", "anim_phases": [5, 11]}),
		"marius:scoop": mv(7, 6, 16, 9, {
			"otg": true, "otg_vz": 7.0, "launch_vz": 6.3, "launch_vx": 1.0, "juggle_vz": 6.2, "move_vx": 1.4, "friction": 0.82,
			"hitstop": 9, "shake": 3.0, "meter": 9,
			"hb": [0, 72, -4, 42], "anim": "launcher", "anim_phases": [7, 12]}),
		# en course : LE TEMPS PRESSE, il plane au ras du sol
		"marius:dash_slide": mv(4, 17, 15, 10, {
			"move_vx": 6.4, "friction": 0.945, "invuln": 18, "launch_vz": 3.8, "launch_vx": 4.6, "otg": true,
			"hitstop": 8, "shake": 3.0,
			"hb": [-6, 74, 4, 62], "anim": "slide", "anim_phases": [4, 28]}),
		# super au sol : L'ENGRENAGE, il ouvre son manteau et la mécanique du temps en jaillit des deux côtés
		"marius:super_spin": mv(18, 50, 20, 7, {
			"is_super": true, "super_hit": true, "meter_cost": G.METER_BAR, "invuln": 72,
			"multihit": 7, "both_sides": true, "depth_bonus": 34, "juggle_vz": 2.2, "launch_vz": 2.2, "launch_vx": 1.2, "kb": 0.4, "hitstun": 30,
			"hitstop": 3, "shake": 3.0, "meter": 0,
			"hb": [-168, 168, 2, 96], "anim": "super_spin"}),
		"marius:super_finish": mv(0, 1, 0, 18, {
			"super_hit": true, "both_sides": true, "depth_bonus": 40, "launch_vz": 6.6, "launch_vx": 7.6,
			"hitstop": 14, "shake": 9.0, "meter": 0, "hb": [-180, 180, 2, 96]}),
		# super aérien : MINUIT PILE, le pendule tombe comme un poids d'horloge
		"marius:super_dive": mv(11, 90, 20, 0, {
			"air": true, "is_super": true, "meter_cost": G.METER_BAR, "invuln": 72,
			"meter": 0, "hb": [0, 0, 0, 0], "anim": "superair_dive"}),
		"marius:dive_wave": mv(0, 1, 0, 37, {
			"super_hit": true, "both_sides": true, "depth_bonus": 44, "otg": true, "small_spark": true,
			"launch_vz": 8.6, "launch_vx": 5.0, "hitstop": 15, "shake": 12.0, "meter": 0, "hb": [0, 130, -6, 62]}),
		"marius:grab_knee": mv(0, 1, 0, 7, {"hitstop": 6, "hitstun": 27, "kb": 0.0, "meter": 6, "shake": 2.0}),
		"marius:grab_knee3": mv(0, 1, 0, 11, {"hitstop": 11, "launch_vz": 3.9, "launch_vx": 6.6, "meter": 10, "shake": 5.0}),

		# ================= LE MUET, CASCADEUR DU MUET (caché : les sept bobines des mondes) =================
		# Léger et imprévisible : tarte, échelle, coup de pied ; il frappe vite et file entre les jambes.
		"muet:jab1": mv(3, 4, 8, 4, {"next": "jab2", "kb": 0.7, "hitstun": 18, "hb": [4, 68, 36, 76], "anim": "atk1", "anim_phases": [5, 10]}),
		"muet:jab2": mv(5, 4, 10, 6, {"next": "jab3", "kb": 1.0, "hitstun": 20, "hb": [4, 96, 34, 70], "anim": "atk2", "anim_phases": [5, 10]}),
		"muet:jab3": mv(5, 4, 11, 7, {"next": "finisher", "kb": 1.4, "hitstun": 22, "hitstop": 6, "hb": [4, 62, 18, 60], "anim": "atk3", "anim_phases": [7, 12]}),
		"muet:finisher": mv(10, 6, 20, 13, {
			"launch_vz": 3.8, "launch_vx": 7.6, "depth_bonus": 14, "both_sides": true,
			"hitstop": 12, "shake": 5.0, "meter": 12,
			"hb": [-24, 96, 14, 84], "anim": "finisher", "anim_phases": [8, 14]}),
		# coup chargé : TARTE À LA CRÈME, en pleine figure
		"muet:charge_spell": mv(14, 16, 15, 11, {
			"travel": 290.0, "kb": 1.8, "hitstun": 44, "hitstop": 6, "shake": 2.5, "meter": 6, "depth_bonus": 8,
			"hb": [10, 300, 28, 82], "anim": "shoot", "anim_phases": [13, 18]}),
		"muet:rising": mv(6, 6, 15, 9, {
			"air": true, "move_vz": 5.6, "move_vx": 0.6, "launch_vz": 7.7, "launch_vx": 0.6, "juggle_vz": 6.4,
			"hitstop": 8, "shake": 3.0, "meter": 9,
			"hb": [-6, 68, 4, 116], "anim": "launcher", "anim_phases": [7, 12]}),
		"muet:air_kick": mv(4, 9, 11, 7, {
			"air": true, "move_vz": -0.8, "move_vx": 2.4, "juggle_vz": 3.8, "launch_vx": 2.0, "launch_vz": 2.6,
			"hitstun": 22, "meter": 7, "shake": 1.5,
			"hb": [0, 64, -8, 46], "anim": "air_attack", "anim_phases": [5, 12]}),
		"muet:spike": mv(5, 60, 12, 10, {
			"air": true, "spike": true, "dive_vz": -8.4, "dive_vx": 2.6, "launch_vx": 0.5,
			"hitstop": 11, "shake": 5.0, "meter": 11,
			"hb": [-10, 64, -30, 40], "anim": "air_attack", "anim_phases": [5, 12]}),
		"muet:scoop": mv(6, 6, 15, 7, {
			"otg": true, "otg_vz": 6.8, "launch_vz": 6.2, "launch_vx": 1.0, "juggle_vz": 6.2, "move_vx": 1.6, "friction": 0.82,
			"hitstop": 8, "shake": 2.5, "meter": 9,
			"hb": [0, 66, -4, 40], "anim": "launcher", "anim_phases": [7, 12]}),
		# en course : LA PEAU DE BANANE
		"muet:dash_slide": mv(3, 17, 15, 8, {
			"move_vx": 6.8, "friction": 0.945, "invuln": 17, "launch_vz": 4.4, "launch_vx": 3.0, "otg": true,
			"hitstop": 7, "shake": 2.5,
			"hb": [-10, 62, 0, 36], "anim": "slide", "anim_phases": [4, 30]}),
		# super au sol : LA BATAILLE DE TARTES, à droite, à gauche, en accéléré
		"muet:super_spin": mv(15, 60, 18, 5, {
			"is_super": true, "super_hit": true, "meter_cost": G.METER_BAR, "invuln": 80,
			"multihit": 7, "both_sides": true, "depth_bonus": 34, "juggle_vz": 2.0, "launch_vz": 1.8, "launch_vx": 1.0, "kb": 0.4, "hitstun": 30,
			"hitstop": 2, "shake": 2.0, "meter": 0,
			"hb": [-190, 190, 14, 90], "anim": "super_spin"}),
		"muet:super_finish": mv(0, 1, 0, 16, {
			"super_hit": true, "both_sides": true, "depth_bonus": 40, "launch_vz": 6.4, "launch_vx": 7.0,
			"hitstop": 13, "shake": 7.0, "meter": 0, "hb": [-200, 200, 6, 92]}),
		# super aérien : À CHEVAL SUR L'ÉCHELLE
		"muet:super_dive": mv(10, 90, 20, 0, {
			"air": true, "is_super": true, "meter_cost": G.METER_BAR, "invuln": 70,
			"meter": 0, "hb": [0, 0, 0, 0], "anim": "superair_dive"}),
		"muet:dive_wave": mv(0, 1, 0, 34, {
			"super_hit": true, "both_sides": true, "depth_bonus": 42, "otg": true, "small_spark": true,
			"launch_vz": 8.6, "launch_vx": 4.6, "hitstop": 14, "shake": 10.0, "meter": 0, "hb": [0, 122, -6, 60]}),
		"muet:grab_knee": mv(0, 1, 0, 5, {"hitstop": 5, "hitstun": 26, "kb": 0.0, "meter": 6, "shake": 1.5}),
		"muet:grab_knee3": mv(0, 1, 0, 9, {"hitstop": 10, "launch_vz": 3.8, "launch_vx": 6.0, "meter": 10, "shake": 4.0}),

		# ---------- ENNEMIS ----------
		"e_punch": mv(22, 4, 26, 8, {
			"hitstun": 24, "kb": 2.2, "meter": 0, "hitstop": 5,
			"hb": [4, 54, 10, 56]}),
		# Chapardeur : coup de clé rapide mais faible
		"e_swipe": mv(12, 4, 18, 5, {
			"hitstun": 18, "kb": 1.6, "meter": 0, "hitstop": 4,
			"hb": [6, 58, 10, 50]}),
		# Patineuse : grand revers au panneau stop, lent mais qui projette
		"e_sign": mv(30, 6, 30, 12, {
			"launch_vz": 4.2, "launch_vx": 4.0, "meter": 0, "hitstop": 8, "shake": 3.5,
			"hb": [0, 70, 0, 72]}),
		"e_smash": mv(32, 5, 34, 14, {
			"launch_vz": 5.0, "launch_vx": 3.5, "meter": 0, "hitstop": 8, "shake": 4.0,
			"hb": [0, 52, 0, 66]}),
		# Néon-Boulevard
		# Chaîneur : la chaîne fouette loin, lente à revenir
		"e_chain": mv(26, 5, 30, 10, {
			"launch_vz": 3.6, "launch_vx": 3.5, "meter": 0, "hitstop": 7, "shake": 3.0,
			"hb": [10, 92, 18, 56]}),
		# Molotov : coup de pied éclair au corps à corps, et le lancer de bouteille
		"e_kick": mv(10, 4, 16, 6, {
			"hitstun": 20, "kb": 2.4, "meter": 0, "hitstop": 5,
			"hb": [6, 60, 14, 50]}),
		"e_throw": mv(30, 4, 26, 0, {"anim": "throw", "hb": [0, 0, 0, 0]}),
		"e_fire": mv(0, 1, 0, 7, {
			"launch_vz": 3.4, "launch_vx": 1.6, "meter": 0, "hitstop": 4, "shake": 1.5, "small_spark": true}),
		# Motard : la moto lancée renverse tout sur son passage
		"e_ride": mv(0, 1, 0, 12, {
			"launch_vz": 4.6, "launch_vx": 5.0, "meter": 0, "hitstop": 6, "shake": 4.0}),
		# Videur : il empoigne et écrase au sol
		"e_slam": mv(30, 6, 38, 16, {
			"launch_vz": 5.6, "launch_vx": 2.5, "meter": 0, "hitstop": 10, "shake": 5.0,
			"hb": [0, 56, 0, 70]}),
		# Reine Châssis : les pneus lâchés en tirant sur la chaîne renversent tout sur leur passage
		"e_tire": mv(0, 1, 0, 10, {
			"launch_vz": 4.0, "launch_vx": 3.6, "meter": 0, "hitstop": 5, "shake": 3.0}),
		# Reine Châssis à pied : la charge, tronçonneuse en avant
		"e_qcharge": mv(0, 1, 0, 12, {
			"launch_vz": 4.6, "launch_vx": 5.2, "meter": 0, "hitstop": 7, "shake": 4.0}),
		# Reine Châssis à pied : la tronçonneuse, longue et lourde
		"e_saw": mv(20, 10, 28, 14, {
			"launch_vz": 4.4, "launch_vx": 4.2, "meter": 0, "hitstop": 7, "shake": 3.5,
			"hb": [6, 86, 10, 60]}),
		# Surineur : coup de lame rapide, puis les poings une fois le couteau perdu
		"e_stab": mv(16, 4, 22, 10, {
			"hitstun": 24, "kb": 2.6, "meter": 0, "hitstop": 6,
			"hb": [6, 70, 14, 50]}),
		"e_jab": mv(14, 4, 18, 6, {
			"hitstun": 20, "kb": 2.0, "meter": 0, "hitstop": 5,
			"hb": [4, 56, 14, 56]}),
		# Le Bas-Port : la Marée Noire
		# Crocheteur : le croc de docker attrape de loin et ramène la victime contre lui
		"e_hook": mv(22, 5, 26, 9, {
			"hitstun": 30, "kb": -3.4, "meter": 0, "hitstop": 7, "shake": 2.0,
			"hb": [10, 92, 14, 58]}),
		# Les Jardins : l'estoc du Lancier, long mais étroit en hauteur (on l'évite en profondeur ou d'un saut)
		"e_spear": mv(26, 5, 30, 10, {
			"hitstun": 28, "kb": 4.2, "meter": 0, "hitstop": 7, "shake": 2.0,
			"hb": [16, 146, 34, 54]}),
		# Lion de Varron : il se tasse, bondit et mord ; on l'évite en profondeur ou d'un saut
		"e_pounce": mv(28, 14, 34, 10, {
			"launch_vz": 3.2, "launch_vx": 3.0, "meter": 0, "hitstop": 7, "shake": 2.5,
			"hb": [10, 92, 4, 50]}),
		# Rétiaire : le trident, et le filet qui immobilise
		"e_trident": mv(20, 5, 26, 9, {
			"hitstun": 26, "kb": 3.4, "meter": 0, "hitstop": 6, "shake": 1.5,
			"hb": [16, 148, 34, 60]}),
		# Porte-flingue : la rafale (les balles sont gérées par Gunfire)
		"e_burst": mv(46, 36, 34, 0, {"hb": [0, 0, 0, 0]}),
		"e_bullet": mv(0, 1, 0, 3, {"hitstun": 14, "kb": 1.2, "meter": 0, "hitstop": 2, "shake": 1.0, "small_spark": true}),
		"e_bullet_end": mv(0, 1, 0, 5, {"launch_vz": 2.8, "launch_vx": 2.4, "meter": 0, "hitstop": 5, "shake": 2.0}),
		# Croupière : les cartes (voir Projectile), et le coup de pied haut
		"e_cards": mv(28, 2, 28, 0, {"anim": "throw", "hb": [0, 0, 0, 0]}),
		"e_card_hit": mv(0, 1, 0, 6, {"hitstun": 20, "kb": 1.8, "meter": 0, "hitstop": 4, "shake": 1.0, "small_spark": true}),
		"e_highkick": mv(18, 5, 22, 9, {
			"hitstun": 26, "kb": 3.6, "meter": 0, "hitstop": 6, "shake": 1.5,
			"hb": [4, 84, 34, 58]}),
		# Le Coffre : le petit coffre au bout de sa chaîne, et la porte blindée en pleine face
		"e_safe": mv(34, 6, 44, 17, {
			"launch_vz": 4.0, "launch_vx": 2.4, "meter": 0, "hitstop": 10, "shake": 5.0,
			"hb": [6, 100, 0, 84]}),
		"e_vbash": mv(26, 7, 38, 11, {"anim": "bash",
			"launch_vz": 3.6, "launch_vx": 5.4, "meter": 0, "hitstop": 8, "shake": 4.0,
			"hb": [0, 98, 6, 80]}),
		# Don Aurelio : l'estoc de la canne-épée, puis le poing d'or
		"e_thrust": mv(22, 6, 26, 13, {
			"hitstun": 32, "kb": 4.2, "meter": 0, "hitstop": 8, "shake": 3.0,
			"hb": [6, 146, 28, 60]}),
		"e_gslam": mv(38, 8, 54, 18, {
			"launch_vz": 5.2, "launch_vx": 3.6, "meter": 0, "hitstop": 10, "shake": 6.0,
			"hb": [-10, 122, 0, 90]}),
		"e_net": mv(34, 2, 34, 0, {"anim": "throw", "hb": [0, 0, 0, 0]}),
		"e_net_hit": mv(0, 1, 0, 4, {"hitstun": 70, "kb": 0.0, "meter": 0, "hitstop": 5, "shake": 1.0}),
		# Myrmillon : le glaive abattu, et le coup de bouclier qui projette loin
		"e_gladius": mv(28, 5, 32, 14, {
			"hitstun": 34, "kb": 3.0, "meter": 0, "hitstop": 8, "shake": 3.0,
			"hb": [0, 94, 20, 84]}),
		# Vigile : matraque électrique par-dessus le bouclier
		"e_baton": mv(26, 5, 34, 13, {
			"hitstun": 40, "kb": 2.6, "meter": 0, "hitstop": 9, "shake": 3.0,
			"hb": [0, 92, 14, 90]}),
		"e_bash": mv(24, 6, 36, 11, {"anim": "bash",
			"launch_vz": 3.6, "launch_vx": 5.4, "meter": 0, "hitstop": 8, "shake": 4.0,
			"hb": [0, 90, 6, 76]}),
		# Varron : l'épée longue, puis les deux lames et la charge
		"e_vslash": mv(22, 6, 26, 14, {
			"hitstun": 32, "kb": 4.0, "meter": 0, "hitstop": 8, "shake": 3.0,
			"hb": [0, 138, 26, 80]}),
		"e_twin": mv(22, 10, 36, 14, {
			"launch_vz": 4.4, "launch_vx": 3.6, "meter": 0, "hitstop": 8, "shake": 4.0,
			"hb": [-10, 138, 16, 90]}),
		# Le Métro : batte, poings du Gros-Maillon, coup de patin et glissade de la Furie, rail du Roi du Tunnel
		"e_bat": mv(24, 5, 28, 9, {
			"hitstun": 26, "kb": 3.2, "meter": 0, "hitstop": 7, "shake": 3.0,
			"hb": [0, 100, 14, 66]}),
		"e_batsmash": mv(34, 5, 32, 14, {
			"anim": "smash", "launch_vz": 4.6, "launch_vx": 2.6, "meter": 0, "hitstop": 8, "shake": 4.0,
			"hb": [0, 88, 0, 84]}),
		"e_haymaker": mv(30, 5, 32, 15, {
			"launch_vz": 4.4, "launch_vx": 5.2, "meter": 0, "hitstop": 9, "shake": 4.5,
			"hb": [0, 98, 18, 82]}),
		"e_hammer": mv(38, 6, 40, 17, {
			"anim": "smash", "launch_vz": 5.0, "launch_vx": 3.0, "meter": 0, "hitstop": 9, "shake": 6.0,
			"hb": [0, 90, 0, 90]}),
		"e_rollkick": mv(18, 6, 22, 7, {
			"hitstun": 24, "kb": 2.8, "meter": 0, "hitstop": 6, "shake": 2.5,
			"hb": [0, 70, 16, 80]}),
		"e_tackle": mv(28, 26, 30, 12, {
			"anim": "tackle", "launch_vz": 4.0, "launch_vx": 4.6, "meter": 0, "hitstop": 7, "shake": 4.0,
			"hb": [-6, 60, 0, 58]}),
		"e_railswing": mv(24, 6, 26, 15, {
			"launch_vz": 4.2, "launch_vx": 4.4, "meter": 0, "hitstop": 9, "shake": 5.0,
			"hb": [-8, 146, 12, 90]}),
		"e_railthrust": mv(18, 6, 26, 15, {
			"anim": "thrust", "launch_vz": 3.8, "launch_vx": 6.0, "meter": 0, "hitstop": 8, "shake": 4.5,
			"hb": [0, 150, 14, 80]}),
		"e_railslam": mv(32, 6, 36, 18, {
			"anim": "slam", "launch_vz": 5.0, "launch_vx": 3.0, "meter": 0, "hitstop": 10, "shake": 7.0, "both_sides": true,
			"hb": [-60, 96, 0, 90]}),
		"e_volt": mv(0, 1, 0, 13, {
			"launch_vz": 4.6, "launch_vx": 2.0, "meter": 0, "hitstop": 8, "shake": 4.0, "both_sides": true}),
		# La Régente : revers, estoc, ruée, toupie, écho, temps arrêté ; puis la lame du Pendule
		"e_rslash": mv(24, 6, 24, 14, {
			"hitstun": 32, "kb": 4.0, "meter": 0, "hitstop": 8, "shake": 3.0,
			"hb": [0, 124, 10, 86]}),
		"e_rthrust": mv(20, 6, 26, 14, {
			"anim": "thrust", "launch_vz": 3.8, "launch_vx": 5.6, "meter": 0, "hitstop": 8, "shake": 4.0,
			"hb": [0, 150, 30, 76]}),
		"e_rcharge": mv(0, 1, 0, 14, {
			"launch_vz": 4.6, "launch_vx": 4.0, "meter": 0, "hitstop": 6, "shake": 4.0,
			"hb": [-20, 96, 16, 84]}),
		"e_rspin": mv(0, 1, 0, 11, {
			"launch_vz": 4.4, "launch_vx": 3.8, "meter": 0, "hitstop": 6, "shake": 3.5, "both_sides": true,
			"hb": [0, 92, 0, 96]}),
		"e_echo": mv(0, 1, 0, 8, {
			"hitstun": 26, "kb": 3.0, "meter": 0, "hitstop": 5, "shake": 2.0,
			"hb": [0, 124, 10, 86]}),
		"e_rstop": mv(0, 1, 0, 26, {
			"launch_vz": 5.0, "launch_vx": 3.0, "meter": 0, "hitstop": 10, "shake": 6.0}),
		"e_rhand": mv(0, 1, 0, 16, {
			"launch_vz": 5.0, "launch_vx": 3.4, "meter": 0, "hitstop": 7, "shake": 4.0}),
		"e_rfall": mv(0, 1, 0, 16, {
			"launch_vz": 5.2, "launch_vx": 2.6, "meter": 0, "hitstop": 7, "shake": 4.0}),
		"e_pendule": mv(0, 1, 0, 20, {
			"launch_vz": 5.4, "launch_vx": 6.0, "meter": 0, "hitstop": 9, "shake": 7.0}),
		# Le Patron : direct du gantelet, revers tournant, uppercut ; colosse : double marteau ; puis ses pouvoirs
		"e_ppunch": mv(24, 6, 22, 15, {
			"launch_vz": 3.6, "launch_vx": 5.4, "meter": 0, "hitstop": 8, "shake": 4.0,
			"hb": [0, 112, 34, 88]}),
		"e_pback": mv(20, 8, 24, 13, {
			"anim": "spin", "launch_vz": 3.8, "launch_vx": 5.0, "meter": 0, "hitstop": 7, "shake": 3.5, "both_sides": true,
			"hb": [0, 98, 34, 88]}),
		"e_pupper": mv(22, 6, 26, 16, {
			"anim": "upper", "launch_vz": 6.6, "launch_vx": 1.6, "meter": 0, "hitstop": 9, "shake": 5.0,
			"hb": [-8, 66, 0, 126]}),
		"e_pslam": mv(28, 6, 28, 20, {
			"launch_vz": 5.2, "launch_vx": 3.0, "meter": 0, "hitstop": 10, "shake": 8.0, "both_sides": true,
			"hb": [-30, 78, 0, 96]}),
		"e_pcharge": mv(0, 1, 0, 16, {
			"launch_vz": 4.8, "launch_vx": 4.6, "meter": 0, "hitstop": 7, "shake": 5.0,
			"hb": [-20, 84, 0, 90]}),
		"e_pbolt": mv(0, 1, 0, 11, {
			"hitstun": 30, "kb": 4.6, "meter": 0, "hitstop": 6, "shake": 2.5}),
		"e_pring": mv(0, 1, 0, 13, {
			"launch_vz": 4.8, "launch_vx": 3.4, "meter": 0, "hitstop": 6, "shake": 3.0}),
		"e_pshard": mv(0, 1, 0, 14, {
			"launch_vz": 5.0, "launch_vx": 2.8, "meter": 0, "hitstop": 7, "shake": 4.0}),
		"e_pbeam": mv(0, 1, 0, 20, {
			"launch_vz": 4.6, "launch_vx": 5.4, "meter": 0, "hitstop": 9, "shake": 5.0}),
		# La Cité Kairos
		"e_rise": mv(20, 6, 26, 11, {
			"launch_vz": 5.2, "launch_vx": 2.2, "meter": 0, "hitstop": 7, "shake": 3.0,
			"hb": [-14, 92, 0, 110]}),
		"e_lunge": mv(28, 6, 28, 12, {
			"anim": "thrust", "hitstun": 28, "kb": 4.4, "meter": 0, "hitstop": 7, "shake": 2.5,
			"hb": [0, 108, 34, 74]}),
		# Le Cœur : les gens du cinéma
		"e_cane": mv(20, 5, 24, 9, {
			"hitstun": 24, "kb": 3.0, "meter": 0, "hitstop": 6, "shake": 2.0, "hb": [0, 82, 24, 66]}),
		"e_fkick": mv(18, 6, 24, 10, {
			"anim": "kick", "hitstun": 26, "kb": 4.4, "meter": 0, "hitstop": 6, "shake": 2.0, "hb": [0, 64, 26, 70]}),
		"e_club": mv(18, 5, 26, 10, {
			"hitstun": 28, "kb": 3.0, "meter": 0, "hitstop": 7, "shake": 2.5, "hb": [0, 60, 4, 84]}),
		"e_beam": mv(38, 22, 30, 0, {"anim": "beam", "hb": [0, 0, 0, 0]}),
		"e_dazzle": mv(0, 1, 0, 3, {"hitstun": 58, "kb": 0.6, "meter": 0, "hitstop": 4, "shake": 1.0}),
		"e_spring": mv(26, 8, 34, 12, {
			"hitstun": 30, "kb": 6.4, "meter": 0, "hitstop": 8, "shake": 3.5, "hb": [20, 160, 40, 76]}),
		"e_wind": mv(76, 2, 18, 0, {"anim": "wind", "hb": [0, 0, 0, 0]}),
		"e_staff": mv(24, 6, 28, 12, {
			"launch_vz": 3.6, "launch_vx": 3.0, "meter": 0, "hitstop": 7, "shake": 3.0, "hb": [0, 102, 14, 64]}),
		"e_dial": mv(40, 8, 34, 0, {"anim": "plant", "hb": [0, 0, 0, 0]}),
		"e_lash": mv(30, 6, 30, 8, {
			"hitstun": 32, "kb": -6.0, "meter": 0, "hitstop": 7, "shake": 2.0, "hb": [24, 142, 30, 78]}),
		"e_salto": mv(26, 10, 26, 13, {
			"anim": "leap", "launch_vz": 4.4, "launch_vx": 4.2, "meter": 0, "hitstop": 8, "shake": 4.0, "hb": [0, 84, 0, 70]}),
		"e_camslam": mv(30, 6, 32, 14, {
			"launch_vz": 4.8, "launch_vx": 2.6, "meter": 0, "hitstop": 9, "shake": 4.5, "hb": [0, 74, 0, 92]}),
		"e_film": mv(74, 4, 60, 0, {"anim": "film", "hb": [0, 0, 0, 0]}),
		"e_mace": mv(24, 7, 28, 11, {
			"hitstun": 28, "kb": 5.0, "meter": 0, "hitstop": 7, "shake": 3.0, "hb": [0, 98, 22, 64]}),
		"e_roll": mv(30, 120, 24, 13, {
			"anim": "roll", "launch_vz": 5.0, "launch_vx": 3.4, "meter": 0, "hitstop": 6, "shake": 4.0, "both_sides": true, "hb": [-24, 26, 0, 46]}),
		"e_iron": mv(26, 7, 32, 15, {
			"hitstun": 32, "kb": 7.0, "meter": 0, "hitstop": 10, "shake": 5.0, "hb": [0, 88, 28, 88]}),
		"e_ball": mv(42, 6, 48, 19, {
			"anim": "smash", "launch_vz": 5.6, "launch_vx": 3.0, "meter": 0, "hitstop": 11, "shake": 7.0, "hb": [0, 114, 0, 104]}),
		"e_gear": mv(0, 1, 0, 11, {"launch_vz": 4.4, "launch_vx": 3.6, "meter": 0, "hitstop": 6, "shake": 3.0}),
		"e_hand": mv(0, 1, 0, 13, {"launch_vz": 4.8, "launch_vx": 2.4, "meter": 0, "hitstop": 7, "shake": 4.0}),
		# le Monteur
		"e_snip": mv(22, 7, 26, 13, {
			"hitstun": 30, "kb": 4.6, "meter": 0, "hitstop": 8, "shake": 3.0, "hb": [0, 136, 30, 74]}),
		"e_cutdown": mv(26, 6, 28, 15, {
			"anim": "slash", "launch_vz": 4.6, "launch_vx": 3.4, "meter": 0, "hitstop": 9, "shake": 4.0, "hb": [0, 124, 0, 104]}),
		"e_cutspin": mv(0, 1, 0, 11, {
			"launch_vz": 4.2, "launch_vx": 4.4, "meter": 0, "hitstop": 6, "shake": 3.0, "both_sides": true, "hb": [-108, 110, 20, 80]}),
		"e_cutrun": mv(0, 1, 0, 14, {
			"launch_vz": 4.6, "launch_vx": 5.0, "meter": 0, "hitstop": 7, "shake": 4.0, "hb": [0, 122, 20, 74]}),
		"e_cutline": mv(0, 1, 0, 17, {"launch_vz": 5.6, "launch_vx": 2.0, "meter": 0, "hitstop": 10, "shake": 6.0}),
		# Marius Kairos
		"e_kthrust": mv(18, 8, 24, 13, {
			"hitstun": 28, "kb": 5.0, "meter": 0, "hitstop": 8, "shake": 3.0, "hb": [0, 138, 36, 78]}),
		"e_krise": mv(20, 7, 26, 15, {
			"anim": "rise", "launch_vz": 6.0, "launch_vx": 2.0, "meter": 0, "hitstop": 9, "shake": 4.0, "hb": [0, 92, 20, 128]}),
		"e_kswing": mv(20, 6, 30, 16, {
			"anim": "swing", "launch_vz": 4.4, "launch_vx": 4.4, "meter": 0, "hitstop": 9, "shake": 4.5, "hb": [0, 96, 0, 104]}),
		"e_krun": mv(0, 1, 0, 14, {
			"launch_vz": 4.6, "launch_vx": 5.0, "meter": 0, "hitstop": 7, "shake": 4.0, "hb": [0, 78, 14, 76]}),
		"e_klance": mv(22, 9, 30, 17, {
			"launch_vz": 4.0, "launch_vx": 6.0, "meter": 0, "hitstop": 10, "shake": 5.0, "hb": [0, 180, 26, 78]}),
		"e_kfist": mv(30, 6, 36, 20, {
			"anim": "slam", "launch_vz": 5.8, "launch_vx": 3.0, "meter": 0, "hitstop": 11, "shake": 7.0, "hb": [-10, 112, 0, 112]}),
		"e_klancerun": mv(0, 1, 0, 18, {
			"launch_vz": 5.0, "launch_vx": 5.6, "meter": 0, "hitstop": 9, "shake": 5.0, "hb": [0, 130, 10, 80]}),
		"e_kbeam": mv(0, 1, 0, 9, {"hitstun": 26, "kb": 2.6, "meter": 0, "hitstop": 4, "shake": 2.0}),
		"e_kbob": mv(0, 1, 0, 22, {"launch_vz": 6.0, "launch_vx": 6.4, "meter": 0, "hitstop": 11, "shake": 8.0}),
		"e_kecho": mv(0, 1, 0, 10, {"hitstun": 26, "kb": 3.4, "meter": 0, "hitstop": 6, "shake": 2.5}),
		# les légendes des cuves
		"e_kesa": mv(24, 6, 28, 13, {
			"hitstun": 30, "kb": 4.0, "meter": 0, "hitstop": 8, "shake": 3.0,
			"hb": [0, 108, 0, 112]}),
		"e_iai": mv(46, 9, 42, 15, {
			"anim": "slash", "launch_vz": 4.4, "launch_vx": 3.6, "meter": 0, "hitstop": 10, "shake": 5.0,
			"hb": [-24, 104, 16, 80]}),
		"e_duel": mv(56, 34, 40, 0, {"anim": "shoot", "hb": [0, 0, 0, 0]}),
		"e_whip": mv(20, 5, 26, 10, {
			"hitstun": 28, "kb": 3.4, "meter": 0, "hitstop": 7, "shake": 2.5,
			"hb": [0, 72, 10, 100]}),
		"e_lariat": mv(34, 30, 34, 16, {
			"anim": "lariat", "launch_vz": 4.0, "launch_vx": 5.2, "meter": 0, "hitstop": 9, "shake": 5.0,
			"hb": [0, 72, 44, 60]}),
		"e_axe": mv(30, 6, 34, 17, {
			"launch_vz": 5.0, "launch_vx": 2.4, "meter": 0, "hitstop": 10, "shake": 6.0,
			"hb": [0, 80, 0, 112]}),
		"e_drill": mv(28, 22, 30, 5, {
			"hitstun": 18, "kb": 0.8, "meter": 0, "hitstop": 3, "shake": 1.5, "small_spark": true,
			"hb": [0, 112, 26, 62]}),
		"e_moon": mv(66, 6, 40, 18, {
			"anim": "leap", "launch_vz": 5.0, "launch_vx": 3.0, "meter": 0, "hitstop": 9, "shake": 6.0, "both_sides": true,
			"hb": [-20, 74, 0, 70]}),
		"e_exosmash": mv(40, 6, 48, 19, {
			"launch_vz": 5.4, "launch_vx": 3.4, "meter": 0, "hitstop": 11, "shake": 7.0,
			"hb": [0, 86, 0, 96]}),
		"e_missiles": mv(34, 34, 40, 0, {"anim": "missiles", "hb": [0, 0, 0, 0]}),
		"e_rocket": mv(0, 1, 0, 13, {"launch_vz": 5.0, "launch_vx": 2.6, "meter": 0, "hitstop": 7, "shake": 4.0}),
		"e_snipe": mv(68, 6, 40, 0, {"hb": [0, 0, 0, 0]}),
		"e_snipe_hit": mv(0, 1, 0, 14, {"launch_vz": 3.6, "launch_vx": 5.0, "meter": 0, "hitstop": 9, "shake": 4.0}),
		"e_hpounce": mv(26, 14, 32, 9, {
			"launch_vz": 3.0, "launch_vx": 3.0, "meter": 0, "hitstop": 6, "shake": 2.5,
			"hb": [6, 66, 4, 64]}),
		"e_lowbite": mv(16, 27, 26, 3, {
			"anim": "bite", "hitstun": 14, "kb": 0.4, "meter": 0, "hitstop": 3, "shake": 1.0, "small_spark": true,
			"hb": [10, 72, 0, 34]}),
		"e_flask": mv(32, 4, 30, 0, {"anim": "throw", "hb": [0, 0, 0, 0]}),
		"e_heal": mv(26, 4, 30, 0, {"anim": "throw", "hb": [0, 0, 0, 0]}),
		"e_acid": mv(0, 1, 0, 5, {"hitstun": 16, "kb": 0.8, "meter": 0, "hitstop": 3, "shake": 1.0, "small_spark": true}),
		"e_syringe": mv(26, 5, 28, 10, {
			"hitstun": 34, "kb": 1.4, "meter": 0, "hitstop": 7, "shake": 2.0,
			"hb": [6, 96, 40, 70]}),
		"e_bomb": mv(30, 6, 26, 0, {"anim": "bomb", "hb": [0, 0, 0, 0]}),
		"e_dive": mv(28, 20, 44, 12, {
			"launch_vz": 3.8, "launch_vx": 5.0, "meter": 0, "hitstop": 8, "shake": 3.5,
			"hb": [0, 68, 10, 52]}),
		"e_laser": mv(46, 4, 34, 0, {"hb": [0, 0, 0, 0]}),
		"e_zap": mv(0, 1, 0, 8, {"hitstun": 26, "kb": 2.4, "meter": 0, "hitstop": 5, "shake": 2.0}),
		"e_vdash": mv(26, 24, 34, 16, {
			"launch_vz": 4.8, "launch_vx": 4.6, "meter": 0, "hitstop": 8, "shake": 5.0,
			"hb": [-10, 138, 16, 90]}),
		# Varron, patterns : enchaînement, riposte du Testudo, ruée d'un bord à l'autre, bond, bouclier qui ricoche
		"e_vslash2": mv(12, 6, 30, 14, {
			"launch_vz": 4.0, "launch_vx": 3.2, "meter": 0, "hitstop": 8, "shake": 4.0,
			"hb": [-6, 138, 16, 90]}),
		"e_vriposte": mv(7, 7, 30, 18, {
			"launch_vz": 4.6, "launch_vx": 4.8, "meter": 0, "hitstop": 10, "shake": 6.0,
			"hb": [-12, 142, 0, 96]}),
		"e_pass": mv(0, 1, 0, 14, {
			"launch_vz": 4.8, "launch_vx": 3.8, "meter": 0, "hitstop": 5, "shake": 4.0, "both_sides": true,
			"hb": [-30, 96, 0, 90]}),
		"e_quake": mv(0, 1, 0, 17, {
			"launch_vz": 5.0, "launch_vx": 3.2, "meter": 0, "hitstop": 7, "shake": 6.0, "both_sides": true}),
		"e_shield_hit": mv(0, 1, 0, 11, {
			"launch_vz": 3.6, "launch_vx": 3.0, "meter": 0, "hitstop": 6, "shake": 3.0}),
		"p_shield_back": mv(0, 1, 0, 34, {"hitstun": 70, "kb": 3.0, "meter": 12, "hitstop": 12, "shake": 7.0}),
		"e_rain": mv(0, 1, 0, 10, {
			"launch_vz": 3.8, "launch_vx": 2.0, "meter": 0, "hitstop": 5, "shake": 3.0}),
		# Don Aurelio, patterns : estocades en rafale, éventail de cartes, charge d'or, cases de roulette
		"e_thrust2": mv(9, 5, 8, 9, {
			"hitstun": 26, "kb": 3.4, "meter": 0, "hitstop": 5, "shake": 2.0,
			"hb": [6, 146, 28, 60]}),
		"e_thrust3": mv(14, 7, 28, 14, {
			"launch_vz": 4.4, "launch_vx": 5.0, "meter": 0, "hitstop": 9, "shake": 5.0,
			"hb": [6, 156, 20, 66]}),
		"e_fan": mv(20, 4, 22, 0, {"hb": [0, 0, 0, 0]}),
		"e_gslam2": mv(24, 7, 34, 15, {
			"launch_vz": 5.0, "launch_vx": 3.4, "meter": 0, "hitstop": 9, "shake": 6.0,
			"hb": [-10, 122, 0, 90]}),
		"e_jackpot": mv(0, 1, 0, 15, {
			"launch_vz": 6.0, "launch_vx": 1.8, "meter": 0, "hitstop": 7, "shake": 5.0}),
		# Débardeur : la caisse écrasée à deux mains, puis il en ramasse une autre sur le quai
		"e_crate": mv(26, 5, 34, 15, {
			"launch_vz": 4.6, "launch_vx": 3.2, "meter": 0, "hitstop": 8, "shake": 4.0,
			"hb": [0, 58, 0, 80]}),
		"e_pickup": mv(30, 1, 30, 0, {"anim": "pickup", "hb": [0, 0, 0, 0]}),
		"e_crate_hit": mv(0, 1, 0, 12, {
			"launch_vz": 4.0, "launch_vx": 2.6, "meter": 0, "hitstop": 6, "shake": 3.0}),
		# Capitaine Sel : l'ancre en fléau (moulinet), l'ancre écrasée au sol (onde), l'ancre lancée qui ramène
		"e_anchor": mv(20, 8, 26, 16, {
			"launch_vz": 4.8, "launch_vx": 4.6, "meter": 0, "hitstop": 8, "shake": 4.0, "both_sides": true,
			"hb": [-70, 96, 0, 80]}),
		"e_cslam": mv(44, 5, 40, 18, {"anim": "slam",
			"launch_vz": 5.2, "launch_vx": 3.0, "meter": 0, "hitstop": 9, "shake": 6.0, "both_sides": true,
			"hb": [-20, 80, 0, 40]}),
		"e_wave": mv(0, 1, 0, 10, {
			"launch_vz": 4.4, "launch_vx": 2.2, "meter": 0, "hitstop": 5, "shake": 2.5, "both_sides": true}),
		"e_chook": mv(38, 40, 36, 6, {"anim": "hook", "hb": [0, 0, 0, 0]}),
		"e_chook_hit": mv(0, 1, 0, 6, {"hitstun": 40, "kb": 0.0, "meter": 0, "hitstop": 6, "shake": 2.0}),
	}
	# barre de fer : chaque héros a ses propres planches (lames rangées, fusil dans le dos ; Bu : vidéos 105-106),
	# calées sur l'image d'impact de chaque vidéo
	for hb in [["nyssa", [4, 8], [7, 10]], ["gravel", [3, 5], [9, 11]], ["wu", [5, 8], [9, 11]]]:
		for k in 2:
			var nm: String = ["bar_swing", "bar_swing2"][k]
			var m: Dictionary = _data[nm].duplicate(true)
			m["anim"] = nm
			m["anim_phases"] = hb[1 + k]
			_data[hb[0] + ":" + nm] = m
	for k in _data:
		_data[k]["name"] = k.get_slice(":", 1) if ":" in k else k
