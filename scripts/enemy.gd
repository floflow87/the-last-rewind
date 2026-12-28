class_name Enemy
extends Fighter
## ENNEMI de la faction des Ferrailles : IA avec jetons d'attaque.
## Sprite fixe tiré de la planche Higgsfield, animé par transformations (balancement, élan, chute).

const BASE := "res://assets/characters/enemies/"
static var _meta: Dictionary = {}
static var _tex: Dictionary = {}
static var _anims: Dictionary = {}    # type -> {nom -> {tex, frames, w, h, origin, fps, loop}} (vidéos Higgsfield)


## Charge (une seule fois) les planches d'un type d'ennemi. Les grosses planches du boss sont en Basis Universal
## (5× plus légères à télécharger) : leur décodage prend un peu de temps, on le fait donc au début du niveau.
static func preload_kind(k: String) -> void:
	if _meta.is_empty():
		_meta = G.load_json(BASE + "enemies.json")
	if _tex.has(k):
		return
	_tex[k] = G.load_texture(BASE + _meta[k].file)
	var jp := BASE + k + "/" + k + ".json"
	if FileAccess.file_exists(jp):
		var man: Dictionary = G.load_json(jp)
		var d := {}
		for n in man.anims:
			var a: Dictionary = man.anims[n]
			a["tex"] = G.load_texture(BASE + k + "/" + a.file)
			d[n] = a
		_anims[k] = d
	if k == "regent":
		preload_kind("regent2")       # ses pouvoirs sont sur une seconde planche
		_anims[k].merge(_anims["regent2"])
	if k == "patron":
		preload_kind("patron2")       # le colosse de sa dernière jauge
	if k == "marius":
		preload_kind("marius2")       # il ne fait plus qu'un avec le Pendule


## Fichiers d'une planche (pour la lire d'avance en arrière-plan)
static func files_of(k: String) -> Array:
	if _meta.is_empty():
		_meta = G.load_json(BASE + "enemies.json")
	var l: Array = [BASE + _meta[k].file]
	var jp := BASE + k + "/" + k + ".json"
	if FileAccess.file_exists(jp):
		var man: Dictionary = G.load_json(jp)
		for n in man.anims:
			l.append(BASE + k + "/" + man.anims[n].file)
	if k == "regent":
		l.append_array(files_of("regent2"))
	if k == "patron":
		l.append_array(files_of("patron2"))
	if k == "marius":
		l.append_array(files_of("marius2"))
	return l


## Rend la mémoire d'une planche dont le niveau n'a plus besoin
static func release_kind(k: String) -> void:
	_tex.erase(k)
	_anims.erase(k)


var anim_t := 0
var _prev_state := -1

var kind := "grunt"
var spd := 1.3
var reach := 44.0
var atk_move := "e_punch"
var hold_dist := 110.0
var slot_y_off := 0.0
var attack_cd := 60
var token_time := 0
var entering := true
var puppet := false      # test des poses : l'IA est coupée, l'état est piloté de l'extérieur
var hshake := 0          # tremblement à l'impact (à la Streets of Rage 4), à la place du flash blanc
var dodge_cd := 0        # Patineuse : délai entre deux esquives
var dodge_vy := 0.0
var ghosts: Array = []   # images rémanentes pendant l'esquive
var grabber = null       # joueur qui le tient (saisie)
var thrown_by = null     # joueur qui l'a projeté : en vol, il renverse les autres ennemis


## Variantes : même animation Higgsfield, couleurs et caractéristiques différentes (à la Streets of Rage)
const VARIANTS := {
	"grunt":   {"base": "grunt", "name": "PILLARD", "hp": 60, "spd": 1.3},
	"grunt_r": {"base": "grunt", "name": "PILLARD ROUGE", "hp": 75, "spd": 1.6, "cd": 0.6,
				"col": [-0.05, 1.3, 0.8, false]},
	"grunt_c": {"base": "grunt", "name": "PILLARD DE CENDRE", "hp": 95, "spd": 1.45, "cd": 0.75, "hold": 0.75,
				"col": [0.6, 0.5, 0.75, false]},
	"brute":   {"base": "brute", "name": "COLOSSE", "hp": 150, "spd": 0.85},
	"brute_v": {"base": "brute", "name": "COLOSSE BLINDÉ", "hp": 240, "spd": 0.95, "cd": 0.8,
				"col": [0.55, 1.2, 0.95, true]},
	"thief":   {"base": "thief", "name": "CHAPARDEUR", "hp": 45, "spd": 2.1, "cd": 0.5, "hold": 0.85},
	"skater":  {"base": "skater", "name": "PATINEUSE", "hp": 85, "spd": 2.3, "cd": 0.9, "hold": 1.25},
	# Néon-Boulevard : la Meute Chromée
	"biker":   {"base": "biker", "name": "CHAÎNEUR", "hp": 80, "spd": 1.4, "cd": 0.9},
	"molotov": {"base": "molotov", "name": "MOLOTOV", "hp": 55, "spd": 2.5, "cd": 0.5, "hold": 1.6},
	"rider":   {"base": "rider", "name": "MOTARD", "hp": 90, "spd": 1.5, "cd": 0.8},
	"bouncer": {"base": "bouncer", "name": "VIDEUR", "hp": 170, "spd": 0.9, "cd": 0.9},
	"knife":   {"base": "knife", "name": "SURINEUR", "hp": 60, "spd": 1.8, "cd": 0.7},
	# Le Bas-Port : la Marée Noire
	"hooker":  {"base": "hooker", "name": "CROCHETEUR", "hp": 75, "spd": 1.5, "cd": 0.8},
	"diver":   {"base": "diver", "name": "PLONGEUR", "hp": 55, "spd": 2.0, "cd": 0.6, "hold": 1.2},
	"docker":  {"base": "docker", "name": "DÉBARDEUR", "hp": 150, "spd": 0.85, "cd": 0.9, "hold": 1.5},
	"captain": {"base": "captain", "name": "CAPITAINE SEL - MAÎTRE DE LA MARÉE NOIRE", "hp": 620, "spd": 1.4, "cd": 0.4, "boss": true},
	# Les Jardins Suspendus : les Fils de l'Arène
	"spear":   {"base": "spear", "name": "LANCIER", "hp": 80, "spd": 1.45, "cd": 1.2, "hold": 1.25},
	"net":     {"base": "net", "name": "RÉTIAIRE", "hp": 65, "spd": 1.9, "cd": 1.1, "hold": 1.35},
	"shield":  {"base": "shield", "name": "MYRMILLON", "hp": 150, "spd": 0.85, "cd": 1.1},
	"lion":    {"base": "lion", "name": "LION DE GUERRE", "hp": 85, "spd": 2.7, "cd": 1.0, "hold": 1.7},
	# Le Quartier Doré : la Maison Valcroze
	"gunner":  {"base": "gunner", "name": "PORTE-FLINGUE", "hp": 60, "spd": 1.55, "cd": 1.0, "hold": 1.6},
	"croupier": {"base": "croupier", "name": "CROUPIÈRE", "hp": 70, "spd": 2.0, "cd": 1.7, "hold": 1.15},
	"vault":   {"base": "vault", "name": "LE COFFRE", "hp": 170, "spd": 0.8, "cd": 1.1},
	"aurelio": {"base": "aurelio", "name": "DON AURELIO VALCROZE - LE PARRAIN", "hp": 540, "spd": 1.75, "cd": 0.5, "boss": true},
	# Le Métro : les Rois du Tunnel
	"batter":  {"base": "batter", "name": "COGNEUR", "hp": 85, "spd": 1.6, "cd": 0.9, "hold": 1.1},
	"chains":  {"base": "chains", "name": "GROS-MAILLON", "hp": 180, "spd": 0.95, "cd": 1.0},
	"roller":  {"base": "roller", "name": "FURIE À ROULETTES", "hp": 70, "spd": 2.6, "cd": 1.0, "hold": 1.5},
	"rail":    {"base": "rail", "name": "RAIL - LE ROI DU TUNNEL", "hp": 620, "spd": 1.75, "cd": 0.5, "boss": true},
	# La Cité Kairos : le Consortium
	"tracker": {"base": "tracker", "name": "TRAQUEUR", "hp": 85, "spd": 2.3, "cd": 0.8, "hold": 1.3},
	"exo":     {"base": "exo", "name": "EXO", "hp": 260, "spd": 0.95, "cd": 1.0},
	"sniper":  {"base": "sniper", "name": "TIREUSE", "hp": 65, "spd": 1.7, "cd": 1.0, "hold": 2.0},
	"hound":   {"base": "hound", "name": "MOLOSSE", "hp": 60, "spd": 3.0, "cd": 0.8, "hold": 1.5},
	"chemist": {"base": "chemist", "name": "LABORANTIN", "hp": 70, "spd": 1.8, "cd": 1.0, "hold": 1.8},
	"flyer":   {"base": "flyer", "name": "VOLTIGEUSE", "hp": 70, "spd": 2.4, "cd": 1.0, "hold": 1.4},
	"raptor":  {"base": "raptor", "name": "RAPACE", "hp": 75, "spd": 2.2, "cd": 1.0, "hold": 1.4},
	# les légendes des cuves : des combattants d'autres époques, réveillés par le Consortium
	"samurai": {"base": "samurai", "name": "LE SAMOURAÏ - SUJET 1615", "hp": 150, "spd": 1.5, "cd": 0.85, "hold": 1.5},
	"cowboy":  {"base": "cowboy", "name": "LE PISTOLERO - SUJET 1881", "hp": 110, "spd": 1.6, "cd": 0.9, "hold": 1.9},
	"wrestler": {"base": "wrestler", "name": "LE CATCHEUR - SUJET 1987", "hp": 240, "spd": 1.2, "cd": 0.9},
	"astro":   {"base": "astro", "name": "L'ASTRONAUTE - SUJET 1969", "hp": 190, "spd": 1.0, "cd": 1.0},
	"guard":   {"base": "guard", "name": "VIGILE", "hp": 130, "spd": 1.15, "cd": 0.95},
	"regent":  {"base": "regent", "name": "LA RÉGENTE - GARDIENNE DU LABO", "hp": 440, "spd": 1.8, "cd": 0.4, "boss": true},
	"patron":  {"base": "patron", "name": "LE PATRON - L'HOMME EN BLANC", "hp": 520, "spd": 1.7, "cd": 0.4, "boss": true},
	# Le Cœur : les gens du cinéma, figés dans la dernière séance
	"extra":   {"base": "extra", "name": "FIGURANT", "hp": 75, "spd": 1.9, "cd": 0.8},
	"usher":   {"base": "usher", "name": "OUVREUSE", "hp": 80, "spd": 1.8, "cd": 0.9, "hold": 1.2},
	"automat": {"base": "automat", "name": "AUTOMATE", "hp": 130, "spd": 1.35, "cd": 1.0, "hold": 1.4},
	"clocker": {"base": "clocker", "name": "HORLOGER", "hp": 90, "spd": 1.4, "cd": 1.1, "hold": 1.6},
	"stunt":   {"base": "stunt", "name": "CASCADEUR", "hp": 85, "spd": 2.6, "cd": 0.9, "hold": 1.4},
	"camera":  {"base": "camera", "name": "OPÉRATEUR", "hp": 120, "spd": 1.3, "cd": 1.0, "hold": 1.5},
	"reeler":  {"base": "reeler", "name": "BOBINEAU", "hp": 110, "spd": 1.9, "cd": 0.9, "hold": 1.4},
	"counter": {"base": "counter", "name": "CONTREPOIDS", "hp": 300, "spd": 0.95, "cd": 1.0},
	"editor":  {"base": "editor", "name": "LE MONTEUR - IL COUPE CE QUI DÉPASSE", "hp": 480, "spd": 1.8, "cd": 0.4, "boss": true},
	"marius":  {"base": "marius", "name": "MARIUS KAIROS - VINGT ANS PLUS TÔT", "hp": 760, "spd": 1.9, "cd": 0.3, "boss": true},
	"varron":  {"base": "varron", "name": "VARRON - MAÎTRE DE L'ARÈNE", "hp": 560, "spd": 1.55, "cd": 0.5, "boss": true},
	# boss de la Meute : à moto, puis à pied à la tronçonneuse
	"queen":   {"base": "queen", "name": "REINE CHÂSSIS - CHEFFE DE LA MEUTE", "hp": 560, "spd": 1.5, "cd": 0.55, "boss": true},
	"boss":    {"base": "boss", "name": "MOIGNON - LE COLOSSE DE FERRAILLE", "hp": 480, "spd": 1.0, "cd": 0.65, "boss": true},
}
var is_boss := false
var regent: Regent = null      # la Régente ou le Patron : leurs pouvoirs (scripts/regent.gd, scripts/patron.gd)
var variant := "grunt"
var display_name := "PILLARD"
var cd_mul := 1.0
var lurk := ""           # "phone" (dans la cabine) ou "lean" (adossé au mur) : il attend, hors du combat
var lurk_out := 0        # images de la sortie (raccroche / se décolle du mur)
var wave_idx := -1       # vague qui le réveille (cabine)
var throw_cd := 0        # Molotov : délai entre deux bouteilles
var thrown := false
var riding := false      # Motard : encore sur sa moto
var ride_phase := 0      # 0 : il fait rugir le moteur, 1 : il fonce
var ride_hits: Array = []
var ride_ty := 0.0
var armor := 0           # Videur : coups encaissés sans broncher
var queen := false       # Reine Châssis
var passes := 0          # Reine : traversées à moto (elle siffle des renforts toutes les deux)
var skid_t := 0          # Reine : images écoulées depuis le dérapage (planche « stop »)
var pull_t := 0          # Reine à pied : elle tire sur la chaîne (images restantes)
var tire_cd := 0         # Reine à pied : délai avant de relâcher des pneus
const PULL_LEN := 70
var charge_t := 0        # Reine à pied : charge tronçonneuse en avant (images restantes)
var charge_cd := 0
var summon_t := 0        # Reine à pied : elle appelle la Meute (images restantes)
var summon_cd := 0
var charge_hit: Array = []
var qstat := {"scie": 0, "charge": 0, "meute": 0, "esquive": 0, "chaine": 0}   # banc --queentest
const CHARGE_LEN := 74
const CHARGE_WIND := 24  # préavis : elle fait rugir la tronçonneuse avant de foncer
const SUMMON_LEN := 50
var emerge_t := 0        # Plongeur : il sort de l'eau par une trappe du quai (images restantes)
const EMERGE_LEN := 60
var cell_t := 0          # gladiateur qui sort du cachot : de l'ombre vers la rue (images restantes)
const CELL_LEN := 44
var cell_h := CELL_H
var drop_vz := 0.0       # il saute sur le monte-charge : chute en cours
var dropping := false
const CELL_H := 46.0     # hauteur du plancher de la charrette
var rage := false        # Capitaine Sel : en colère sous la moitié de sa vie
var slam_cd := 0         # Capitaine Sel : ancre écrasée au sol (onde de choc)
var hook_cd := 0         # Capitaine Sel : ancre lancée qui ramène sa cible
var hook_target = null
var cstat := {"fleau": 0, "onde": 0, "ancre": 0, "abordage": 0, "esquive": 0}   # banc --captaintest

var guard := 0           # Myrmillon, Varron : coups de face que le bouclier arrête encore
var guard_max := 0
var guard_cd := 0        # images avant que la garde se referme
var block_t := 0         # il encaisse derrière son bouclier (images restantes)
const BLOCK_LEN := 20
var rage_t := 0          # Varron : il jette son bouclier et tire sa seconde épée (images restantes)
const RAGE_LEN := 110
var dash_cd := 0         # Varron à deux épées : charge
var turn_t := 0          # Coffre : il met du temps à se retourner, c'est là qu'on le frappe dans le dos
const TURN_LEN := 46
var order_t := 0         # Don Aurelio : il donne un ordre à ses hommes (images restantes)
const ORDER_LEN := 56
var vstat := {"garde": 0, "brisee": 0, "charge": 0, "renforts": 0, "phase": 1}   # banc --varrontest


func setup(vk: String) -> void:
	add_to_group("enemies")
	team = 1
	var vd: Dictionary = VARIANTS.get(vk, VARIANTS.grunt)
	variant = vk
	display_name = vd.name
	is_boss = vd.get("boss", false)
	cd_mul = vd.get("cd", 1.0)
	var k: String = vd.base
	kind = k
	if vd.has("col"):
		var c: Array = vd.col
		var mat := material as ShaderMaterial
		mat.set_shader_parameter("hue", c[0])
		mat.set_shader_parameter("sat", c[1])
		mat.set_shader_parameter("val", c[2])
		mat.set_shader_parameter("protect_skin", c[3])
	preload_kind(k)
	hold_dist = randf_range(95, 140)
	slot_y_off = randf_range(-34, 34)
	attack_cd = randi_range(30, 90)
	hp = 60
	body_w = 22.0
	body_h = 62.0
	if k == "brute" or k == "boss":
		hp = 150
		spd = 0.85
		reach = 48.0
		atk_move = "e_smash"
		body_w = 30.0
		body_h = 78.0
	elif k == "thief":
		reach = 40.0
		atk_move = "e_swipe"
		body_w = 20.0
		body_h = 54.0
	elif k == "skater":
		reach = 56.0
		atk_move = "e_sign"
		body_w = 22.0
		body_h = 66.0
	elif k == "biker":
		reach = 74.0
		atk_move = "e_chain"
	elif k == "molotov":
		reach = 40.0
		atk_move = "e_kick"
		throw_cd = randi_range(40, 120)
	elif k == "rider" or k == "queen":
		riding = true
		reach = 40.0
		atk_move = "e_punch"
		body_w = 40.0
		body_h = 60.0
		preload_kind("queen_foot" if k == "queen" else "rider_foot")
	elif k == "bouncer":
		reach = 44.0
		atk_move = "e_slam"
		body_w = 30.0
		body_h = 80.0
		armor = 2
	elif k == "knife":
		reach = 52.0
		atk_move = "e_stab"
		preload_kind("knife_bare")
	elif k == "hooker":
		reach = 66.0
		atk_move = "e_hook"
	elif k == "spear":
		reach = 112.0
		atk_move = "e_spear"
	elif k == "lion":
		reach = 118.0
		atk_move = "e_pounce"
		body_w = 50.0
		body_h = 46.0
	elif k == "gunner":
		reach = 60.0
		atk_move = "e_burst"
		throw_cd = randi_range(20, 90)
	elif k == "croupier":
		reach = 62.0
		atk_move = "e_highkick"
		throw_cd = randi_range(40, 120)
	elif k == "vault":
		reach = 84.0
		atk_move = "e_safe"
		body_w = 32.0
		body_h = 80.0
		guard_max = 5
	elif k == "batter":
		reach = 82.0
		atk_move = "e_bat"
	elif k == "chains":
		reach = 78.0
		atk_move = "e_haymaker"
		body_w = 32.0
		body_h = 84.0
		armor = 2
		throw_cd = randi_range(90, 200)
	elif k == "roller":
		reach = 60.0
		atk_move = "e_rollkick"
		body_h = 66.0
		throw_cd = randi_range(60, 160)
	elif k == "rail":
		reach = 112.0
		atk_move = "e_railswing"
		body_w = 34.0
		body_h = 92.0
		armor = 3
		summon_cd = 420
	elif k == "regent":
		reach = 116.0
		atk_move = "e_rslash"
		body_w = 28.0
		body_h = 84.0
		armor = 3
	elif k == "patron":
		reach = 104.0
		atk_move = "e_ppunch"
		body_w = 30.0
		body_h = 86.0
		armor = 3
	elif k in CoeurFoes.KINDS:
		CoeurFoes.setup(self, k)
	elif k == "editor":
		reach = 118.0
		atk_move = "e_snip"
		body_w = 28.0
		body_h = 82.0
		armor = 3
	elif k == "marius":
		reach = 108.0
		atk_move = "e_kthrust"
		body_w = 28.0
		body_h = 86.0
		armor = 3
	elif k == "tracker":
		reach = 96.0
		atk_move = "e_rise"
		throw_cd = randi_range(60, 160)
	elif k == "samurai":
		reach = 100.0
		atk_move = "e_kesa"
		body_h = 82.0
		armor = 1
		throw_cd = randi_range(40, 120)
	elif k == "cowboy":
		reach = 62.0
		atk_move = "e_whip"
		throw_cd = randi_range(30, 100)
	elif k == "wrestler":
		reach = 74.0
		atk_move = "e_axe"
		body_w = 36.0
		body_h = 90.0
		armor = 3
		throw_cd = randi_range(60, 150)
	elif k == "astro":
		reach = 98.0
		atk_move = "e_drill"
		body_w = 36.0
		body_h = 86.0
		armor = 2
		throw_cd = randi_range(60, 150)
	elif k == "exo":
		reach = 84.0
		atk_move = "e_exosmash"
		body_w = 44.0
		body_h = 92.0
		armor = 3
		throw_cd = randi_range(90, 200)
	elif k == "sniper":
		reach = 60.0
		atk_move = "e_snipe"
		throw_cd = randi_range(30, 110)
	elif k == "hound":
		reach = 100.0
		atk_move = "e_hpounce"
		body_w = 48.0
		body_h = 44.0
	elif k == "chemist":
		reach = 84.0
		atk_move = "e_syringe"
		throw_cd = randi_range(40, 120)
	elif k == "flyer":
		reach = 60.0
		atk_move = "e_dive"
		throw_cd = randi_range(60, 150)
	elif k == "raptor":
		reach = 60.0
		atk_move = "e_laser"
		body_w = 56.0
		body_h = 50.0
		throw_cd = randi_range(120, 240)
	elif k == "aurelio":
		reach = 112.0
		atk_move = "e_thrust"
		body_w = 34.0
		body_h = 88.0
		armor = 3
		summon_cd = 200
		preload_kind("aurelio2")
	elif k == "net":
		reach = 112.0
		atk_move = "e_trident"
		throw_cd = randi_range(60, 150)
	elif k == "guard":
		reach = 74.0
		atk_move = "e_baton"
		body_w = 30.0
		body_h = 80.0
		guard_max = 3
	elif k == "shield":
		reach = 70.0
		atk_move = "e_gladius"
		body_w = 30.0
		body_h = 78.0
		guard_max = 3
	elif k == "varron":
		reach = 104.0
		atk_move = "e_vslash"
		body_w = 34.0
		body_h = 88.0
		guard_max = 3
		summon_cd = 300
		dash_cd = 120
		preload_kind("varron2")
	elif k == "diver":
		reach = 50.0
		atk_move = "e_stab"
	elif k == "docker":
		reach = 46.0
		atk_move = "e_crate"
		body_w = 30.0
		body_h = 84.0
		throw_cd = randi_range(60, 140)
	elif k == "captain":
		reach = 64.0
		atk_move = "e_anchor"
		body_w = 40.0
		body_h = 90.0
		slam_cd = 150
		hook_cd = 90
		summon_cd = 480
		armor = 3
	if vk == "queen":
		queen = true
		body_w = 44.0
		body_h = 80.0
	guard = guard_max
	hp = vd.hp
	spd = vd.spd
	hold_dist *= vd.get("hold", 1.0)
	attack_cd = int(attack_cd * cd_mul)
	hp_max = hp
	vis_scale = G.CHAR_SCALE
	body_w *= vis_scale
	body_h *= vis_scale
	reach *= vis_scale
	gz = HOVER.get(k, 0.0)


## Régente, Patron, Monteur, Marius : leur combat est dans un script à part
func _take_script() -> void:
	if kind in ["regent", "patron", "patron2", "editor", "marius", "marius2"] and not is_instance_valid(regent) and hp > 0:
		regent = Regent.attach(self) if kind == "regent" else Monteur.attach_editor(self) if kind == "editor" else Marius.attach_marius(self) if kind.begins_with("marius") else Patron.attach_patron(self)


func _physics_process(_d: float) -> void:
	if G.game != null and G.game.ultra_frozen(self):
		queue_redraw()     # Ultra : figé jusqu'à l'onde finale
		return
	if Entree.on():
		anim += 1          # un boss se dévoile : personne ne bouge
		sync_node()
		return
	if puppet:
		_puppet_tick()
		return
	if hitstop > 0:
		hitstop -= 1
		sync_node()
		return
	if lurk != "":
		_lurk_tick()
		sync_node()
		return
	common_tick()
	attack_cd = maxi(0, attack_cd - 1)
	throw_cd = maxi(0, throw_cd - 1)
	dodge_cd = maxi(0, dodge_cd - 1)
	var p: Fighter = null
	p = pick_player()
	if riding and state in [ST.IDLE, ST.WALK]:
		_ride_tick(p)
		sync_node()
		return
	if emerge_t > 0:
		# le Plongeur jaillit de la trappe : intouchable le temps de sortir de l'eau
		emerge_t -= 1
		anim += 1
		state = ST.IDLE
		invuln = maxi(invuln, 2)
		if emerge_t == EMERGE_LEN - 2:
			G.game.fx_dust(gx, gy)
			Audio.cue("slide", -6.0)
		if emerge_t == 0:
			attack_cd = 20
		sync_node()
		return
	if dropping:
		# il tombe d'un palier sur la plateforme ; intouchable jusqu'à l'atterrissage
		anim += 1
		invuln = maxi(invuln, 2)
		state = ST.IDLE
		drop_vz -= G.GRAV
		gz += drop_vz
		if gz <= 0.0:
			gz = 0.0
			dropping = false
			attack_cd = maxi(attack_cd, 24)
			G.shake = maxf(G.shake, 2.0)
			G.game.fx_dust(gx - 8, gy)
			G.game.fx_dust(gx + 8, gy)
			Audio.cue("wood_hit", -8.0)
		sync_node()
		return
	if hop_t > 0:
		# bond d'une plateforme à l'autre : on peut le cueillir en plein vol
		if not (state in [ST.IDLE, ST.WALK]):
			hop_t = 0
		else:
			hop_t -= 1
			var hk := 1.0 - float(hop_t) / HOP_LEN
			state = ST.WALK
			gx = lerpf(hop_a.x, hop_b.x, hk)
			gz = sin(hk * PI) * 58.0
			if hop_t == 0:
				gz = 0.0
				attack_cd = 10
				G.game.fx_dust(gx, gy)
				Audio.cue("wood_hit", -10.0)
			sync_node()
			return
	if cell_t > 0:
		# il sort de l'ombre du cachot, saute de la charrette, puis se bat ; intouchable jusque-là
		cell_t -= 1
		anim += 1
		invuln = maxi(invuln, 2)
		state = ST.WALK if cell_t > 0 else ST.IDLE
		var k := 1.0 - float(cell_t) / CELL_LEN
		gz = cell_h * (1.0 - clampf((k - 0.6) / 0.4, 0.0, 1.0) ** 2)
		if k > 0.6:
			gy += 0.9
		var l := clampf(k / 0.5, 0.0, 1.0)
		if cell_t == 0:
			gz = 0.0
			attack_cd = 24
			G.game.fx_dust(gx, gy)
			Audio.cue("slide", -8.0)
		sync_node()
		modulate = Color(l, l, l, clampf(k / 0.2, 0.0, 1.0))      # après sync_node : pas de clignotement
		return
	if not ghosts.is_empty() and state != ST.DODGE and spec != "passages":
		ghosts.pop_back()      # esquive ou charge finie (même interrompue) : les images rémanentes s'effacent
	if kind == "lion" and p != null and attack_cd == 0 and not has_token and state in [ST.IDLE, ST.WALK] and absf(p.gx - gx) < 250.0 and not _lion_busy():
		G.tokens -= 1          # un fauve n'attend pas son tour ; mais jamais deux bonds à la fois
		has_token = true
	_power_tick()
	block_t = maxi(0, block_t - 1)
	if guard < guard_max:
		guard_cd -= 1
		if guard_cd <= 0:
			guard = guard_max
	if kind == "varron2" and Engine.get_physics_frames() % 90 == 0:
		armor = mini(armor + 1, 3)
	if spec == "" and is_boss:
		spec_cd = maxi(0, spec_cd - 1)      # l'attente court même pendant qu'il frappe ou encaisse
	if spec != "" and not (state in [ST.IDLE, ST.WALK]):
		_spec_stop()       # interrompu en plein coup spécial
	if spec != "" and hp > 0 and move == null:
		_spec_tick(p)
		sync_node()
		return
	if kind == "chains" and hp > 0 and state in [ST.IDLE, ST.WALK] and move == null and _seize_try(p):
		sync_node()
		return
	if (kind == "varron" or kind == "varron2") and hp > 0 and state in [ST.IDLE, ST.WALK] and move == null:
		if _varron_tick(p):
			sync_node()
			return
	if (kind == "aurelio" or kind == "aurelio2") and hp > 0 and state in [ST.IDLE, ST.WALK] and move == null:
		if _aurelio_tick(p):
			sync_node()
			return
	if kind == "rail" and hp > 0 and state in [ST.IDLE, ST.WALK] and move == null:
		if _rail_tick(p):
			sync_node()
			return
	if kind in ["regent", "patron", "patron2", "editor", "marius", "marius2"]:
		_take_script()
		if hp > 0 and state in [ST.IDLE, ST.WALK] and move == null and is_instance_valid(regent) and regent.tick(p):
			sync_node()
			return
	if kind in KAIROS:
		if tele_t > 0 and not (state in [ST.IDLE, ST.WALK]):
			tele_t = 0             # touché pendant qu'il réapparaît : la téléportation est rompue
			alpha = 1.0
		if hp > 0 and state in [ST.IDLE, ST.WALK] and move == null and _kairos_tick(p):
			sync_node()
			return
	if kind in CoeurFoes.KINDS:
		if not (state in [ST.IDLE, ST.WALK]) and get_meta("cut", 0) > 0:
			set_meta("cut", 0)
			alpha = 1.0
		if hp > 0 and state in [ST.IDLE, ST.WALK] and move == null and CoeurFoes.tick(self, p):
			sync_node()
			return
	if block_t > 0 and state in [ST.IDLE, ST.WALK]:
		anim += 1          # derrière son bouclier : il ne bouge pas
		sync_node()
		return
	if kind == "captain" and Engine.get_physics_frames() % 90 == 0:
		armor = mini(armor + 1, 3)      # le vieux loup de mer encaisse : son armure revient avec le temps
	if kind == "captain" and hp > 0 and state in [ST.IDLE, ST.WALK] and move == null:
		if _captain_tick(p):
			sync_node()
			return
	if queen and kind == "queen_foot" and hp > 0:
		# à pied, elle tire de temps en temps sur une chaîne du plafond : trois pneus traversent l'arène
		if pull_t > 0:
			if state != ST.IDLE and state != ST.WALK:
				pull_t = 0        # frappée pendant qu'elle tire : la chaîne lui échappe
			else:
				pull_t -= 1
				state = ST.IDLE
				vx = 0.0
				if pull_t == 34:
					_release_tires()
				sync_node()
				return
		elif charge_t > 0:
			if state != ST.IDLE and state != ST.WALK:
				charge_t = 0      # frappée pendant la charge : elle s'arrête net
			else:
				_charge_tick()
				sync_node()
				return
		elif summon_t > 0:
			if state != ST.IDLE and state != ST.WALK:
				summon_t = 0
			else:
				summon_t -= 1
				state = ST.IDLE
				vx = 0.0
				if summon_t == SUMMON_LEN - 12:
					_summon()       # le sifflet part tout de suite, même si on la frappe ensuite
				sync_node()
				return
		else:
			tire_cd -= 1
			charge_cd -= 1
			summon_cd -= 1
			var free := state in [ST.IDLE, ST.WALK] and move == null
			var foes := get_tree().get_nodes_in_group("enemies").size()
			if free and tire_cd <= 0:
				pull_t = PULL_LEN
				qstat.chaine += 1
				tire_cd = randi_range(620, 860)
				token_release()
				sync_node()
				return
			if free and summon_cd <= 0 and foes < 3:
				# elle siffle la Meute : deux sbires accourent par les côtés
				summon_t = SUMMON_LEN
				qstat.meute += 1
				summon_cd = randi_range(900, 1250)
				token_release()
				G.game.fx_text(gx, gy - 4, 70, "LA MEUTE, À MOI !", Color(1.0, 0.35, 0.75))
				sync_node()
				return
			if free and charge_cd <= 0 and p != null and absf(p.gx - gx) > 120 and absf(p.gx - gx) < 430 and absf(p.gy - gy) < 40:
				charge_t = CHARGE_LEN
				qstat.charge += 1
				charge_cd = randi_range(280, 420)
				charge_hit.clear()
				facing = 1 if p.gx >= gx else -1
				token_release()
				sync_node()
				return
			# la tronçonneuse : elle n'attend pas son tour pour frapper
			if free and p != null and attack_cd == 0 and not has_token and absf(p.gx - gx) < 200:
				G.tokens -= 1
				has_token = true

	match state:
		ST.IDLE, ST.WALK:
			if p == null or p.state == ST.DEAD:
				token_release()
				state = ST.IDLE
			else:
				var want := 1 if p.gx >= gx else -1
				if kind == "vault" and want != facing and not entering:
					# lourd et encombré : il ne se retourne pas tout de suite
					turn_t += 1
					token_release()
					if turn_t < TURN_LEN:
						state = ST.IDLE
						sync_node()
						return
				turn_t = 0
				facing = want
				if try_dodge(p):
					sync_node()
					return
				var side := -1 if gx < p.gx else 1
				# Furie à roulettes : elle prend son élan et traverse l'arène épaule en avant
				if kind == "roller" and throw_cd == 0 and not has_token and not entering and absf(p.gx - gx) > 110 and absf(p.gx - gx) < 300 and absf(p.gy - gy) < 12:
					move_start("e_tackle")
					throw_cd = randi_range(200, 320)
					sync_node()
					return
				var tx: float
				var ty: float
				# Molotov : de loin, il lance une bouteille enflammée là où se tient le joueur
				if (kind == "molotov" or kind == "docker" or kind == "net") and throw_cd == 0 and not has_token and absf(p.gx - gx) > 120 and absf(p.gx - gx) < 330 \
						and p.gz < 20 and gx > G.arena_l + 10 and gx < G.arena_r - 10:
					move_start("e_net" if kind == "net" else "e_throw")
					thrown = false
					throw_cd = randi_range(170, 260) if kind != "net" else randi_range(260, 380)
					sync_node()
					return
				# Croupière : de loin, trois cartes en éventail
				# (jamais pendant qu'un Porte-flingue tire ou qu'une autre lance : on peut toujours esquiver une chose à la fois)
				if kind == "croupier" and throw_cd == 0 and not has_token and not _ranged_busy() and absf(p.gx - gx) > 90 and absf(p.gx - gx) < 330 \
						and gx > G.arena_l + 10 and gx < G.arena_r - 10:
					move_start("e_cards")
					thrown = false
					throw_cd = randi_range(210, 320)
					sync_node()
					return
				# Porte-flingue : il se met sur la ligne du joueur, à bonne distance, et lâche une rafale
				if kind == "gunner":
					if _gunner_tick(p, side):
						sync_node()
						return
				elif not has_token and attack_cd == 0 and absf(p.gx - gx) < 170:
					token_take()
				var attacked := false
				if kind == "gunner":
					attacked = true      # déplacement déjà fait
				elif has_token:
					tx = p.gx + side * reach
					ty = p.gy
					token_time += 1
					# armes longues des Jardins : ils frappent dès que la cible est à portée, même collée à eux
					var long_arm: bool = kind in ["spear", "net", "shield", "guard", "lion", "varron", "varron2", "croupier", "vault", "aurelio", "aurelio2", "batter", "chains", "roller", "rail", "regent", "patron", "patron2", "tracker", "exo", "hound", "chemist", "samurai", "cowboy", "wrestler", "astro", "extra", "usher", "automat", "clocker", "stunt", "camera", "reeler", "counter", "editor", "marius", "marius2"] and absf(p.gx - gx) < reach + 6.0
					if long_arm:
						tx = gx
					if (long_arm or absf(tx - gx) < 6) and absf(p.gy - gy) < 6 and p.gz < 20:
						# le Myrmillon alterne le glaive et le coup de bouclier
						move_start(_kairos_pick(p) if kind in KAIROS else CoeurFoes.pick(self, p) if kind in CoeurFoes.KINDS else regent.pick(p) if (kind.begins_with("patron") or kind.begins_with("marius") or kind == "editor") and is_instance_valid(regent) else "e_bash" if kind in ["shield", "guard"] and randf() < 0.45 else "e_vbash" if kind == "vault" and randf() < 0.45 else "e_batsmash" if kind == "batter" and randf() < 0.35 else "e_hammer" if kind == "chains" and randf() < 0.45 else "e_railthrust" if kind == "rail" and randf() < 0.45 else "e_rthrust" if kind == "regent" and randf() < 0.45 else atk_move)
						combo_n = 0
						if atk_move == "e_saw":
							qstat.scie += 1
						attacked = true
					elif token_time > 200:
						token_release()
						attack_cd = 60
				else:
					token_time = 0
					tx = p.gx + side * hold_dist
					ty = p.gy + slot_y_off
				if not attacked:
					tx = clampf(tx, G.arena_l + 30, G.arena_r - 30)
					if G.arena_t > -INF:
						# allée verticale verrouillée : il revient entre les murs, jamais planté dans la rue d'à côté, hors d'atteinte
						for r in G.floors:
							if r.get("cam", "") == "follow":
								var ox := G.floor_dx(r, gy)
								tx = clampf(tx, float(r.x0) + ox + 10.0, float(r.x1) + ox - 10.0)
					var tr: Trains = G.game.trains
					if tr != null:
						# une rame est annoncée : presque tous dégagent la voie ; les têtes brûlées s'attardent
						if tr.danger(gx, gy) and get_instance_id() / 7 % 3 != 0:
							tx = gx
							ty = tr.safe_y(gx, gy)
						elif not has_token or tr.danger(gx, ty):
							var sy := tr.safe_y(gx, ty)
							if sy != ty:
								# chacun sa ligne sur le quai : ils ne s'empilent pas au bord de la voie
								ty = sy + signf(sy - ty) * float(get_instance_id() / 7 % 4) * 9.0
					var mx := clampf(tx - gx, -spd, spd)
					var my := clampf(ty - gy, -spd * 0.7, spd * 0.7)
					if absf(tx - gx) < 3: mx = 0.0
					if absf(ty - gy) < 3: my = 0.0
					gx += mx
					gy += my
					state = ST.WALK if (mx != 0 or my != 0) else ST.IDLE

		ST.ATTACK:
			mframe += 1
			gx += vx
			vx *= move.friction
			if kind in KAIROS:
				_kairos_attack()
			elif kind in CoeurFoes.KINDS:
				CoeurFoes.attack(self)
			if move.name == "e_throw":
				if mframe >= move.startup and not thrown:
					thrown = true
					var pl: Fighter = pick_player()
					if pl != null:
						var pr := Projectile.new()
						if kind == "docker":
							pr.crate_to(gx + facing * 10, gy, 80, pl.gx + randf_range(-8, 8), pl.gy, self)
						else:
							pr.throw_to(gx + facing * 14, gy, 52, pl.gx + randf_range(-10, 10), pl.gy, self)
						G.game.world.add_child(pr)
			elif move.name == "e_net":
				if mframe >= move.startup and not thrown:
					thrown = true
					var pl: Fighter = pick_player()
					if pl != null:
						var nt := Projectile.new()
						nt.net_to(gx + facing * 40.0, gy, 62.0, pl.gx, pl.gy, self)
						G.game.world.add_child(nt)
						Audio.cue("slide", -8.0)
			elif move.name == "e_cards":
				if mframe >= move.startup and not thrown:
					thrown = true
					Audio.cue("slide", -7.0)
					for i in 3:
						var cd := Projectile.new()
						cd.card_from(gx + facing * 34.0, gy, 46.0, facing, (i - 1) * 0.75, self)
						G.game.world.add_child(cd)
			elif move.name == "e_fan":
				if mframe >= move.startup and not thrown:
					thrown = true
					Audio.cue("slide", -5.0)
					for i in 5:
						var cd := Projectile.new()
						cd.card_from(gx + facing * 34.0, gy, 46.0, facing, (i - 2) * 0.62, self)
						G.game.world.add_child(cd)
			elif move.name in ["e_thrust2", "e_thrust3"] and mframe == move.startup - 3:
				vx = facing * (7.0 if move.name == "e_thrust2" else 9.0)      # il se fend : chaque estocade gagne du terrain
				G.game.fx_dust(gx - facing * 12, gy)
				Audio.cue("sword", -4.0)
			elif move.name in ["e_gslam", "e_gslam2"] and mframe == move.startup + 1:
				# le poing d'or s'abat : deux ondes au ras du sol ; ensuite il est vidé, son or ne le protège plus
				G.shake = maxf(G.shake, 7.0)
				Audio.cue("metal", 0.0)
				if move.name == "e_gslam":
					armor = 0
				for d in [-1, 1]:
					G.game.fx_dust(gx + d * 34, gy)
					var wv := Projectile.new()
					wv.wave_from(gx + d * 44, gy, d, self)
					wv.gold = true
					G.game.world.add_child(wv)
			elif move.name == "e_pounce":
				# le lion se tasse, puis bondit toutes griffes dehors
				if mframe == move.startup:
					Audio.cue("slide", -4.0)
					G.game.fx_dust(gx - facing * 26, gy)
				if mframe >= move.startup and mframe < move.startup + move.active:
					gx = clampf(gx + facing * 6.0, G.arena_l + 14, G.arena_r - 14)
				elif mframe == move.startup + move.active:
					G.game.fx_dust(gx, gy)
			elif move.name == "e_tackle" and mframe > move.startup and mframe <= move.startup + move.active:
				gx = clampf(gx + facing * 6.4, G.arena_l + 14, G.arena_r - 14)
				if mframe % 4 == 0:
					G.game.fx_dust(gx - facing * 26, gy)
				if mframe == move.startup + 1:
					Audio.cue("slide", -3.0)
			elif move.name in ["e_hammer", "e_railslam"] and mframe == move.startup + 1:
				# le sol se fend sous le choc ; le rail, lui, y décharge le courant
				var el: bool = move.name == "e_railslam"
				G.shake = maxf(G.shake, 6.0)
				Audio.cue("metal", 0.0)
				for d in ([-1, 1] if el else [facing]):
					G.game.fx_dust(gx + d * 34, gy)
					var wv := Projectile.new()
					wv.wave_from(gx + d * 48, gy, d, self)
					wv.volt = el
					G.game.world.add_child(wv)
			elif move.name in ["e_railthrust", "e_rthrust"] and mframe == move.startup - 3:
				vx = facing * 7.0
			elif move.name == "e_vdash" and mframe > move.startup and mframe <= move.startup + move.active:
				gx += facing * 5.4
				if mframe % 4 == 0:
					G.game.fx_dust(gx - facing * 20, gy)
				if mframe == move.startup + 1:
					Audio.cue("slide", -4.0)
			elif move.name == "e_chook":
				_chook_tick()
			elif move.name == "e_cslam" and mframe == move.startup + 1:
				# l'ancre s'abat : le quai tremble et deux ondes filent au ras du sol, de chaque côté
				G.shake = maxf(G.shake, 6.0)
				Audio.cue("metal", -2.0)
				for d in [-1, 1]:
					G.game.fx_dust(gx + d * 30, gy)
					var wv := Projectile.new()
					wv.wave_from(gx + d * 40, gy, d, self)
					G.game.world.add_child(wv)
			elif mframe == move.startup + 1:
				# impact au sol du coup lourd : poussière + secousse, même dans le vide
				if kind == "brute" or kind == "bouncer" or kind == "docker" or kind == "captain" or kind == "vault" or kind == "chains":
					G.game.fx_dust(gx + facing * 30, gy)
					G.shake = max(G.shake, 2.0)
				else:
					vx = facing * 2.0   # petit pas en avant sur le coup
			if move_is_active() and not (move.name in ["e_throw", "e_pickup", "e_chook", "e_net", "e_burst", "e_cards", "e_fan", "e_snipe", "e_flask", "e_heal", "e_missiles", "e_bomb", "e_laser", "e_duel", "e_beam", "e_wind", "e_dial", "e_film"]):
				attack_check()
				if move == null:           # paré : son coup est cassé net
					sync_node()
					return
			if mframe >= move_total():
				var done: String = move.name
				move = null
				state = ST.IDLE
				if _boss_chain(done):
					sync_node()
					return
				token_release()
				attack_cd = int(randi_range(50, 110) * cd_mul)
				if kind == "varron2":
					attack_cd = randi_range(75, 125)      # il souffle entre deux doubles tailles : la fenêtre du joueur
				if kind in ["regent", "editor"] or kind.begins_with("patron") or kind.begins_with("marius"):
					attack_cd = randi_range(80, 125) - 22 * (regent.act if is_instance_valid(regent) else 0)      # son écho frappe encore : elle, elle attend
				if kind.begins_with("aurelio"):
					attack_cd = randi_range(45, 85)       # il reprend son souffle : la fenêtre du joueur
				if done == "e_chook":
					hook_target = null
				if done == "e_throw" and kind == "docker":
					move_start("e_pickup")    # il ramasse une autre caisse sur le quai

		ST.HITSTUN:
			stun -= 1
			gx += vx
			vx *= 0.85
			if stun <= 0:
				state = ST.IDLE
				attack_cd = maxi(attack_cd, 30)

		ST.DODGE:
			# glissade en arrière et de côté, puis contre-attaque rapide
			timer -= 1
			ghosts.push_front(Vector2(gx, gy))
			if ghosts.size() > 5:
				ghosts.pop_back()
			gx += vx
			vx *= 0.9
			var dbd := G.band(gx, gy)
			gy = clampf(gy + dodge_vy, dbd.x, dbd.y)
			if timer <= 0:
				ghosts.clear()
				state = ST.IDLE
				attack_cd = 0

		ST.AIRBORNE:
			air_physics()
			if thrown_by != null:
				_thrown_hits()

		ST.GRABBED:
			# tenu par un joueur : il ne fait rien ; se libère si le joueur est touché ou lâche
			if grabber == null or not is_instance_valid(grabber) or grabber.state != ST.GRAB or grabber.held != self:
				grabber = null
				state = ST.IDLE
				attack_cd = maxi(attack_cd, 60)

		ST.KNOCKDOWN:
			thrown_by = null
			if kind == "knife":
				# première chute : le couteau lui échappe, il finira aux poings
				_set_kind("knife_bare")
				atk_move = "e_jab"
				reach = 42.0 * vis_scale
			elif kind == "rider" or kind == "queen":
				_set_kind("queen_foot" if kind == "queen" else "rider_foot")
				if queen:
					tire_cd = 240
					# à pied : la tronçonneuse
					atk_move = "e_saw"
					reach = 60.0 * vis_scale
					spd = 1.7
					cd_mul = 0.25          # bien plus de coups de tronçonneuse
					charge_cd = 200
					summon_cd = 420
			timer -= 1
			if timer <= 0:
				state = ST.GETUP
				timer = 22
				invuln = 26

		ST.GETUP:
			timer -= 1
			if timer <= 0:
				if kind == "bouncer":
					armor = 2
				state = ST.IDLE
				attack_cd = maxi(attack_cd, 40)

		ST.DEAD:
			token_release()
			timer -= 1
			alpha = timer / 70.0
			if timer <= 0:
				G.game.kos += 1
				if G.pidx_of(last_hitter) >= 0:
					G.pkos[G.pidx_of(last_hitter)] += 1
				G.add_score(hp_max * 3, last_hitter)
				# Éclats lâchés au KO
				var n := 6 if is_boss else (2 if kind == "brute" else (1 if randf() < 0.6 else 0))
				for i in n:
					var pk := Pickup.new()
					pk.setup("eclat", gx + randf_range(-10, 10), gy + randf_range(-6, 6))
					G.game.world.add_child(pk)
				queue_free()
				return

	# une fois entré dans l'arène, il ne peut plus en sortir
	if entering:
		if gx > G.arena_l + 20 and gx < G.arena_r - 20:
			entering = false
	else:
		gx = clampf(gx, G.arena_l + 10, G.arena_r - 10)
	sync_node()


## Porte-flingue : vrai s'il vient de lancer sa rafale. Un seul tireur à la fois (deux en coop).
func _ranged_busy() -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e is Enemy and e.move != null and e.move.name in ["e_burst", "e_cards"]:
			return true
	return false


func _gunner_tick(p: Fighter, side: int) -> bool:
	var d := absf(p.gx - gx)
	var busy := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e.move != null and e.move.name == "e_burst":
			busy += 1
	var ready: bool = throw_cd == 0 and busy < (1 if G.game.players.size() < 2 else 2) and not entering
	var inside := gx > G.arena_l + 14 and gx < G.arena_r - 14
	var cornered := gx < G.arena_l + 46 or gx > G.arena_r - 46
	if ready and inside and absf(p.gy - gy) < 5.0 and (d > 90.0 or cornered) and d < 420.0:
		vx = 0.0
		move_start("e_burst")
		throw_cd = randi_range(170, 260)
		for e in get_tree().get_nodes_in_group("enemies"):
			if e != self and e.kind == "gunner":
				e.throw_cd = maxi(e.throw_cd, 150)       # les autres tireurs attendent : pas de relais sans répit
		var gf := Gunfire.new()
		gf.setup(self)
		G.game.ground_fx.add_child(gf)
		Audio.cue("metal_hit", -14.0)       # il arme
		return true
	if attack_cd > 0 and throw_cd > 90 and not entering:
		state = ST.IDLE           # il recharge sur place : c'est le moment de lui tomber dessus
		return false
	var want := clampf(170.0 if ready else hold_dist, 120.0, 250.0)
	var tx := clampf(p.gx + side * want, G.arena_l + 30, G.arena_r - 30)
	var ty: float = p.gy if ready else p.gy + slot_y_off * 1.4
	var k := 0.8 if d < 90.0 else 1.0        # à reculons, il est plus lent que n'importe quel héros
	var mx := clampf(tx - gx, -spd * k, spd * k)
	var my := clampf(ty - gy, -spd * 0.7, spd * 0.7)
	if absf(tx - gx) < 3: mx = 0.0
	if absf(ty - gy) < 3: my = 0.0
	gx += mx
	gy += my
	state = ST.WALK if (mx != 0 or my != 0) else ST.IDLE
	return false


# ------------------------------------------------------------------ saisie
func grabbed_by(p) -> void:
	grabber = p
	state = ST.GRABBED
	gz = 0.0              # un volant attrapé au vol est ramené au sol
	move = null
	vx = 0.0
	vz = 0.0
	stun = 0
	hitstop = 0
	hit_list = []
	ghosts.clear()
	token_release()
	attack_cd = maxi(attack_cd, 75)   # coup en cours annulé, et pas de riposte immédiate en sortant de la prise
	facing = -p.facing


## Projeté : renverse les ennemis qu'il percute en vol (bowling)
func _thrown_hits() -> void:
	if not is_instance_valid(thrown_by):
		thrown_by = null
		return
	var m: Dictionary = Moves.get_move("thrown_body")
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or not is_instance_valid(e) or e.is_boss:
			continue
		if e.state in [ST.DEAD, ST.KNOCKDOWN, ST.GETUP, ST.AIRBORNE, ST.GRABBED] or e.invuln > 0:
			continue
		if absf(e.gx - gx) < 18.0 and absf(e.gy - gy) < G.DEPTH_TOL:
			var f: int = thrown_by.facing
			thrown_by.facing = int(signf(vx)) if vx != 0.0 else f
			e.take_hit(thrown_by, m)
			thrown_by.facing = f
			G.combo += 1
			G.combo_timer = G.COMBO_WINDOW
			G.add_score(m.dmg * 5, thrown_by)
			G.shake = maxf(G.shake, m.shake)
			G.game.fx_spark(e.gx, e.gy + 1, e.gz + e.body_h * 0.6, true, e)


# ------------------------------------------------------------------ Néon-Boulevard
## Reine : la chaîne tirée libère trois pneus qui roulent d'un bord à l'autre, sur trois lignes (une reste libre)
func _release_tires() -> void:
	if G.game == null:
		return
	G.shake = maxf(G.shake, 3.0)
	Audio.cue("metal", -2.0)
	var dir := 1 if randf() < 0.5 else -1
	var x0: float = (G.arena_l - 30.0) if dir > 0 else (G.arena_r + 30.0)
	var lanes: Array = []
	for i in 4:
		lanes.append(lerpf(G.band(gx, gy).x + 12.0, G.band(gx, gy).y - 10.0, i / 3.0))
	lanes.shuffle()
	for i in 3:
		var tr := Projectile.new()
		tr.roll_from(x0, lanes[i], dir, self, i * 22)
		G.game.world.add_child(tr)


## Charge de la Reine à pied : préavis (le moteur rugit), puis elle fonce tronçonneuse en avant jusqu'au bord
func _charge_tick() -> void:
	charge_t -= 1
	anim += 1
	var el := CHARGE_LEN - charge_t
	state = ST.WALK
	vx = 0.0
	if el < CHARGE_WIND:
		if el % 6 == 0:
			G.game.fx_dust(gx - facing * 16, gy)
			Audio.cue("metal", -10.0)
		G.shake = maxf(G.shake, 0.8)
		return
	gx += facing * 6.2
	if el % 4 == 0:
		G.game.fx_dust(gx - facing * 20, gy)
	for pl in G.game.players:
		if pl in charge_hit or not pl.visible or pl.invuln > 0 or pl.gz > 40.0:
			continue
		if pl.state == ST.DEAD or pl.state == ST.KNOCKDOWN or pl.state == ST.AIRBORNE:
			continue
		if absf(pl.gx - gx) < 34.0 * vis_scale and absf(pl.gy - gy) < G.DEPTH_TOL + 4:
			charge_hit.append(pl)
			pl.take_hit(self, Moves.get_move("e_qcharge"))
	if gx <= G.arena_l + 30.0 or gx >= G.arena_r - 30.0:
		gx = clampf(gx, G.arena_l + 30.0, G.arena_r - 30.0)
		charge_t = 0
		G.shake = maxf(G.shake, 3.0)
		attack_cd = 30


## La Reine appelle deux sbires de la Meute (jamais plus de trois ennemis à l'écran)
func _summon() -> void:
	if G.game == null:
		return
	G.shake = maxf(G.shake, 2.0)
	Audio.cue("metal", -6.0)
	var pool: Array = ["docker", "hooker", "diver"] if kind == "captain" else ["spear", "net", "shield"] if kind == "varron2" else ["gunner", "croupier", "gunner"] if kind.begins_with("aurelio") else ["batter", "roller", "batter"] if kind == "rail" else ["biker", "knife", "molotov"]
	for i in (1 if kind == "varron2" or kind == "rail" or kind.begins_with("aurelio") else 2):
		if get_tree().get_nodes_in_group("enemies").size() < 4:
			G.game.spawn_enemy(pool[randi() % pool.size()])


func _lion_busy() -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and is_instance_valid(e) and e.get("kind") == "lion" and (e.has_token or e.state == ST.ATTACK):
			return true
	return false


## Varron, à mi-vie : deux lions de guerre jaillissent, un de chaque côté de l'arène
func _loose_lions() -> void:
	vstat.lions = 2
	G.shake = maxf(G.shake, 5.0)
	Audio.cue("metal", 0.0)
	G.game.fx_text(gx, gy - 4, 90, "LÂCHEZ LES LIONS !", Color(1.0, 0.75, 0.3), true)
	for d in [-1, 1]:
		var e := Enemy.new()
		e.setup("lion")
		var n: int = G.game.alive_players().size()
		if n > 1:
			e.hp = roundi(e.hp * (1.0 + 0.35 * (n - 1)))
			e.hp_max = e.hp
		e.gx = G.arena_l - 50.0 if d < 0 else G.arena_r + 50.0
		var b := G.band(clampf(e.gx, G.arena_l + 20, G.arena_r - 20), gy)
		e.gy = lerpf(b.x, b.y, 0.3 if d < 0 else 0.75)
		e.facing = -d
		e.slot_y_off = 26.0 * d
		e.attack_cd = 30 if d < 0 else 75      # l'un après l'autre : on a le temps de lire chaque bond
		G.game.world.add_child(e)


## Capitaine Sel : ses coups spéciaux (true s'il en commence un, l'IA ordinaire est alors sautée)
func _captain_tick(p: Fighter) -> bool:
	slam_cd -= 1
	hook_cd -= 1
	summon_cd -= 1
	if summon_t > 0:
		summon_t -= 1
		state = ST.IDLE
		vx = 0.0
		if summon_t == SUMMON_LEN - 12:
			_summon()
		return true
	if p == null or p.state == ST.DEAD:
		return false
	var dx := absf(p.gx - gx)
	var dy := absf(p.gy - gy)
	var foes := get_tree().get_nodes_in_group("enemies").size()
	if not rage and hp < hp_max * 0.5:
		# à mi-vie, le vieux loup de mer voit rouge : plus rapide, coups plus rapprochés
		rage = true
		spd *= 1.2
		cd_mul *= 0.6
		slam_cd = mini(slam_cd, 40)
		G.shake = maxf(G.shake, 4.0)
		G.game.fx_text(gx, gy - 4, 70, "PERSONNE NE QUITTE MON QUAI !", Color(1.0, 0.45, 0.3))
	var rk := 0.65 if rage else 1.0
	if summon_cd <= 0 and foes < 3 and hp < hp_max * 0.85:
		# il siffle l'équipage : deux hommes de la Marée Noire accourent
		summon_t = SUMMON_LEN
		summon_cd = randi_range(900, 1200)
		cstat.abordage += 1
		token_release()
		G.game.fx_text(gx, gy - 4, 70, "À L'ABORDAGE !", Color(0.45, 0.85, 1.0))
		return true
	if hook_cd <= 0 and dx > 95 and dx < 240 and dy < G.DEPTH_TOL + 6 and p.gz < 20:
		facing = 1 if p.gx >= gx else -1
		token_release()
		move_start("e_chook")
		hook_cd = int(randi_range(240, 360) * rk)
		hook_target = null
		cstat.ancre += 1
		return true
	if slam_cd <= 0 and dx < 220:
		facing = 1 if p.gx >= gx else -1
		token_release()
		move_start("e_cslam")
		slam_cd = int(randi_range(200, 300) * rk)
		cstat.onde += 1
		return true
	# le fléau : il n'attend pas son tour pour frapper
	if attack_cd > 0 and dx < 90:
		attack_cd -= 1      # au contact, il enchaîne : son délai fond deux fois plus vite
	if attack_cd == 0 and not has_token and dx < 240:
		G.tokens -= 1
		has_token = true
	return false


## pas de clignotement pendant sa transformation
func steady() -> bool:
	return rage_t > 0 or spec == "passages" or spec == "k_devoile" or spec.begins_with("r_") or tele_t > 0


## Varron : à mi-vie il jette son bouclier et tire sa seconde épée ; ensuite il charge et fait ouvrir les grilles
func _varron_tick(p: Fighter) -> bool:
	if rage_t > 0:
		rage_t -= 1
		anim += 1
		vx = 0.0
		state = ST.IDLE
		invuln = maxi(invuln, 2)
		if rage_t == int(RAGE_LEN * 0.82):
			var sh := BossHazard.new()
			sh.shield(gx + facing * 20.0, gy, facing, p.gy if p != null else gy, self, true)
			G.game.world.add_child(sh)
			Audio.cue("sword", 0.0)
		if rage_t == RAGE_LEN / 2:
			Audio.cue("metal", 0.0)
			G.shake = maxf(G.shake, 4.0)
		if rage_t == 0:
			_set_kind("varron2")
			atk_move = "e_twin"
			reach = 100.0 * vis_scale
			spd *= 1.3
			armor = 3
			attack_cd = 20
			spec_cd = 150
			summon_cd = maxi(summon_cd, 900)
			_loose_lions()
		return true
	if kind == "varron" and hp < hp_max * 0.5:
		rage_t = RAGE_LEN
		if p != null:
			facing = 1 if p.gx >= gx else -1
		guard = 0
		guard_max = 0
		block_t = 0
		vstat.phase = 2
		token_release()
		G.game.fx_text(gx, gy - 4, 78, "ASSEZ JOUÉ !", Color(1.0, 0.75, 0.3))
		return true
	if p == null or p.state == ST.DEAD:
		return false
	var dx := absf(p.gx - gx)
	var dy := absf(p.gy - gy)
	if not entering and _spec_pick(["bouclier", "testudo", "javelots"] if kind == "varron" else ["passages", "bond", "javelots"], p):
		return true
	if kind == "varron2":
		dash_cd -= 1
		summon_cd -= 1
		if summon_cd <= 0 and get_tree().get_nodes_in_group("enemies").size() < 3:
			summon_cd = randi_range(700, 1000)
			vstat.renforts += 1
			G.game.fx_text(gx, gy - 4, 78, "OUVREZ LES GRILLES !", Color(1.0, 0.75, 0.3))
			_summon()
			return false
		if dash_cd <= 0 and dx > 120 and dx < 320 and dy < G.DEPTH_TOL + 8:
			facing = 1 if p.gx >= gx else -1
			token_release()
			move_start("e_vdash")
			dash_cd = randi_range(200, 320)
			vstat.charge += 1
			return true
	# le maître de l'arène n'attend pas son tour pour frapper
	if attack_cd == 0 and not has_token and dx < 240:
		G.tokens -= 1
		has_token = true
	return false


## Don Aurelio : à la canne-épée, il fait donner ses hommes ; à mi-vie il avale un Éclat et devient une statue d'or vivante
func _aurelio_tick(p: Fighter) -> bool:
	if rage_t > 0:
		rage_t -= 1
		anim += 1
		vx = 0.0
		state = ST.IDLE
		invuln = maxi(invuln, 2)
		if rage_t == RAGE_LEN / 3:
			Audio.cue("metal", 0.0)
			G.shake = maxf(G.shake, 5.0)
		if rage_t == 0:
			_set_kind("aurelio2")
			power_t = POWER_LEN
			G.game.fx_text(gx, gy - 4, 100, "INVINCIBLE !", Color(1.0, 0.85, 0.35), true)
			atk_move = "e_gslam"
			reach = 92.0 * vis_scale
			spd *= 0.86        # tout en or, mais il ne traîne plus
			armor = 5
			summon_cd = 600
			attack_cd = 30
			spec_cd = 70
		return true
	if order_t > 0:
		order_t -= 1
		anim += 1
		vx = 0.0
		state = ST.IDLE
		if order_t == ORDER_LEN / 2:
			_summon()
		return true
	if kind == "aurelio" and hp < hp_max * 0.5:
		rage_t = RAGE_LEN
		if p != null:
			facing = 1 if p.gx >= gx else -1
		vstat.phase = 2
		token_release()
		G.game.fx_text(gx, gy - 4, 78, "JE VAUX DE L'OR !", Color(1.0, 0.82, 0.3))
		return true
	if kind == "aurelio2" and Engine.get_physics_frames() % 70 == 0:
		armor = mini(armor + 1, 5)      # l'or se referme peu à peu
	elif kind == "aurelio" and Engine.get_physics_frames() % 90 == 0:
		armor = mini(armor + 1, 3)
	if p == null or p.state == ST.DEAD or entering:
		return false
	if _spec_pick(["pieces", "eventail", "rafale"] if kind == "aurelio" else ["roulette", "bond", "passages", "pieces"], p):
		return true
	summon_cd -= 1
	if summon_cd <= 0 and get_tree().get_nodes_in_group("enemies").size() < 3:
		summon_cd = randi_range(720, 960) if kind == "aurelio" else randi_range(900, 1200)
		vstat.renforts += 1
		token_release()
		G.game.fx_text(gx, gy - 4, 78, "MESSIEURS, FAITES VOS JEUX !" if kind == "aurelio" else "RIEN NE VA PLUS !", Color(1.0, 0.82, 0.3))
		if kind == "aurelio":
			order_t = ORDER_LEN
			return true
		_summon()
		return false
	if attack_cd == 0 and not has_token and absf(p.gx - gx) < 240:
		G.tokens -= 1
		has_token = true
	return false


# ------------------------------------------------------------------ Gros-Maillon : il attrape un héros et le jette sur la voie
var victim: Player = null
var seize_track := -1


func _seize_try(p: Fighter) -> bool:
	var tr: Trains = G.game.trains
	if tr == null or throw_cd > 0 or entering or not (p is Player) or absf(p.gx - gx) > 84.0 or absf(p.gy - gy) > 13.0 or p.gz > 4.0 or p.invuln > 0:
		return false
	if not (p.state in [ST.IDLE, ST.WALK, ST.ATTACK, ST.HITSTUN]) or tr.danger(gx, gy) or tr.free_track(gx, gy) < 0:
		return false
	for o in G.game.players:
		if is_instance_valid(o) and o.state == ST.GRABBED:
			return false
	spec = "voie"
	spec_t = 0
	throw_cd = 300         # s'il est interrompu, il ne recommence pas aussitôt
	victim = p
	token_release()
	facing = 1 if p.gx >= gx else -1
	G.game.fx_text(gx, gy - 4, 100, "VIENS LÀ !", G.C_DANGER)
	return true


func seize_broken() -> void:
	if G.demo:
		print("[voie] prise rompue à l'image %d" % spec_t)
	_spec_stop()
	victim = null
	throw_cd = randi_range(320, 460)
	state = ST.HITSTUN
	stun = 50
	vx = -facing * 1.5
	armor = 2


func _seize_tick() -> void:
	const REACH := 28       # préavis, bras tendus : on l'évite d'un pas de côté, d'un saut ou d'une esquive
	const LIFT := 46
	const HOLD := 100
	var ok := victim != null and is_instance_valid(victim)
	if spec_t < REACH:
		pose = ["attack", mini(5, spec_t / 5)]
		if ok and absf(victim.gx - gx) > 40.0:
			gx += facing * 1.3
		return
	if spec_t == REACH:
		var v: Player = victim
		if not ok or (v.gx - gx) * facing < -6.0 or absf(v.gx - gx) > 66.0 or absf(v.gy - gy) > 15.0 or v.gz > 10.0 or v.invuln > 0 or not (v.state in [ST.IDLE, ST.WALK, ST.ATTACK, ST.HITSTUN, ST.LAND, ST.TAUNT]):
			victim = null          # raté : il brasse l'air, c'est le moment de le punir
			throw_cd = randi_range(200, 320)
		else:
			armor = 0              # il porte quelqu'un : un seul coup d'un équipier le fait lâcher
			v.seized_by(self)
			Audio.cue("metal", -4.0)
			G.shake = maxf(G.shake, 3.0)
	if victim == null and spec_t > HOLD:
		pose = ["smash", clampi(7 + (spec_t - HOLD) / 5, 7, 15)]
		if spec_t > HOLD + 45:
			throw_cd = randi_range(420, 620)
			armor = 2
			_spec_end(60, 90, 30)
		return
	if victim == null:
		pose = ["attack", clampi(6 + (spec_t - REACH) / 5, 6, 13)]
		if spec_t > REACH + 42:
			_spec_end(60, 90, 30)
		return
	if spec_t < HOLD:
		if not ok or victim.state != ST.GRABBED:
			seize_broken()
			return
		var k := smoothstep(0.0, 1.0, clampf(float(spec_t - REACH) / (LIFT - REACH), 0.0, 1.0))
		pose = ["smash", int(k * 2.0) if k < 1.0 else 2 + (spec_t / 7) % 4]
		victim.gx = lerpf(victim.gx, gx + facing * 2.0, 0.2 + 0.8 * k)
		victim.gy = gy + 1.0
		victim.gz = 98.0 * k + (sin(spec_t * 0.9) * 1.5 if k >= 1.0 else 0.0)
		victim.facing = facing
		return
	if spec_t == HOLD:
		var tr: Trains = G.game.trains
		seize_track = tr.free_track(gx, gy) if tr != null else -1
		var v: Player = victim
		if seize_track >= 0:
			var tk: Dictionary = tr.tracks[seize_track]
			v.tossed((float(tk.y0) + float(tk.y1)) * 0.5, facing)
			tr.call_train(seize_track, self)      # la cloche sonne dès qu'il touche les rails : juste le temps de remonter
			if G.demo:
				print("[voie] un héros jeté sur la voie %d en x=%d" % [seize_track, int(gx)])
		else:
			v.tossed(gy, facing)                  # plus de voie libre : il le jette sur le quai
		victim = null
		G.game.fx_text(gx, gy - 4, 100, "BON VOYAGE !", Color(1.0, 0.82, 0.3))
		Audio.cue("slide", 0.0)
		G.shake = maxf(G.shake, 4.0)
	pose = ["smash", 7]


# ------------------------------------------------------------------ La Cité Kairos
const KAIROS := ["tracker", "exo", "sniper", "hound", "chemist", "flyer", "raptor", "samurai", "cowboy", "wrestler", "astro"]
const HOVER := {"flyer": 52.0, "raptor": 78.0}      # altitude de croisière
const TELE_LEN := 40
const DUEL_GAP := 34         # Pistolero : images entre ses deux coups de feu
var tele_t := 0              # Traqueur : disparition puis réapparition dans le dos (images restantes)
var heal_cd := 200           # Laborantin : délai entre deux soins
var talon_x := 0.0           # Rapace : là où il lâche sa proie
var talon_at := 0            # Rapace : image à laquelle il a refermé ses serres
var lock_at := Vector2.ZERO  # Rapace : point visé par le rayon


func _kairos_others(names: Array) -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e is Enemy and e.move != null and e.move.name in names:
			n += 1
	return n


## Coup au contact, selon l'ennemi
func _kairos_pick(_p: Fighter) -> String:
	match kind:
		"tracker":
			return "e_lunge" if randf() < 0.45 else "e_rise"
		"hound":
			# un bond de loin, puis une morsure au contact, et ainsi de suite
			var n := atk_move
			atk_move = "e_lowbite" if n == "e_hpounce" else "e_hpounce"
			reach = (62.0 if atk_move == "e_lowbite" else 100.0) * vis_scale
			return n
	return atk_move


## Se déplace vers (tx, ty) sans attaquer
func _glide(tx: float, ty: float, k := 1.0) -> void:
	tx = clampf(tx, G.arena_l + 30, G.arena_r - 30)
	var mx := clampf(tx - gx, -spd * k, spd * k)
	var my := clampf(ty - gy, -spd * 0.6 * k, spd * 0.6 * k)
	if absf(tx - gx) < 3: mx = 0.0
	if absf(ty - gy) < 3: my = 0.0
	gx += mx
	gy += my
	if entering and gx > G.arena_l + 20 and gx < G.arena_r - 20:
		entering = false
	state = ST.WALK if absf(mx) > 0.4 or absf(my) > 0.4 else ST.IDLE


## Vrai si l'ennemi a déjà géré cette image (sinon, l'approche ordinaire prend le relais)
func _kairos_tick(p: Fighter) -> bool:
	if HOVER.has(kind):
		gz = move_toward(gz, HOVER[kind] + sin(anim * 0.06) * 4.0, 1.8)
	if p == null or p.state == ST.DEAD:
		return false
	heal_cd = maxi(0, heal_cd - 1)
	var dx := absf(p.gx - gx)
	var side := -1 if gx < p.gx else 1
	var inside := gx > G.arena_l + 16 and gx < G.arena_r - 16
	match kind:
		"tracker":
			if tele_t > 0:
				_tele_tick(p)
				return true
			if throw_cd == 0 and not has_token and inside and dx > 80.0 and dx < 330.0 and p.gz < 10.0:
				tele_t = TELE_LEN
				throw_cd = randi_range(230, 340)
				Tech.spawn("blink", self, gx, gy + 1)
				Audio.cue("slide", -4.0)
				return true
		"exo":
			if throw_cd == 0 and not has_token and inside and dx > 110.0 and _kairos_others(["e_missiles"]) == 0:
				throw_cd = randi_range(330, 460)
				facing = -side
				move_start("e_missiles")
				return true
		"samurai":
			# iaï : main au fourreau, un éclat sur la lame, puis il traverse la ligne d'un seul trait
			if throw_cd == 0 and not has_token and inside and dx > 90.0 and dx < 260.0 and absf(p.gy - gy) < 8.0 and p.gz < 20.0 and _kairos_others(["e_iai"]) == 0:
				throw_cd = randi_range(300, 430)
				facing = -side
				vx = 0.0
				move_start("e_iai")
				Audio.cue("melee", -12.0)
				return true
		"cowboy":
			# duel : deux balles, la seconde sur la nouvelle ligne du joueur
			if throw_cd == 0 and not has_token and inside and dx > 100.0 and absf(p.gy - gy) < 7.0 and _kairos_others(["e_duel", "e_snipe"]) == 0:
				throw_cd = randi_range(290, 420)
				facing = -side
				vx = 0.0
				move_start("e_duel")
				Tech.spawn("aim", self, gx, gy)
				Audio.cue("metal_hit", -12.0)
				return true
		"wrestler":
			# corde à linge : il s'élance de loin, bras tendu
			if throw_cd == 0 and not has_token and inside and dx > 110.0 and dx < 300.0 and absf(p.gy - gy) < 10.0 and _kairos_others(["e_lariat"]) == 0:
				throw_cd = randi_range(320, 450)
				facing = -side
				vx = 0.0
				move_start("e_lariat")
				return true
		"astro":
			# bond en apesanteur : il plane jusqu'au joueur et s'abat foreuse la première
			if throw_cd == 0 and not has_token and inside and dx > 80.0 and dx < 320.0 and _kairos_others(["e_moon"]) == 0:
				throw_cd = randi_range(340, 480)
				facing = -side
				vx = 0.0
				lock_at = Vector2(p.gx, p.gy)
				hop_a = Vector2(gx, gy)
				move_start("e_moon")
				return true
		"sniper":
			facing = -side
			var cornered := gx < G.arena_l + 46 or gx > G.arena_r - 46
			if throw_cd == 0 and inside and absf(p.gy - gy) < 7.0 and (dx > 110.0 or cornered) and _kairos_others(["e_snipe"]) < (1 if G.game.players.size() < 2 else 2):
				throw_cd = randi_range(130, 210)
				vx = 0.0
				move_start("e_snipe")
				Tech.spawn("aim", self, gx, gy)
				Audio.cue("metal_hit", -14.0)
				return true
			var want := 230.0
			# acculée, elle passe de l'autre côté du joueur
			if dx < 90.0 and cornered:
				_glide(p.gx - side * want, p.gy + (26.0 if gy >= p.gy else -26.0), 1.35)
			else:
				_glide(p.gx + side * want, p.gy if throw_cd < 40 else p.gy + slot_y_off, 0.8 if dx < 110.0 else 1.0)
			return true
		"hound":
			# la meute n'attend pas son tour, mais jamais deux bonds à la fois
			if attack_cd == 0 and not has_token and dx < 230.0 and _kairos_others(["e_hpounce", "e_lowbite"]) == 0:
				G.tokens -= 1
				has_token = true
		"chemist":
			if inside and heal_cd == 0 and not has_token:
				for e in get_tree().get_nodes_in_group("enemies"):
					if e != self and e is Enemy and e.hp > 0 and e.hp < e.hp_max * 0.6 and not e.is_boss and e.state in [ST.IDLE, ST.WALK] and absf(e.gx - gx) < 280.0:
						lock_at = Vector2(e.gx, e.gy)
						hook_target = e
						facing = 1 if e.gx >= gx else -1
						heal_cd = randi_range(420, 560)
						thrown = false
						move_start("e_heal")
						return true
			if throw_cd == 0 and inside and not has_token and dx > 90.0 and dx < 330.0 and _kairos_others(["e_flask"]) == 0:
				throw_cd = randi_range(200, 300)
				thrown = false
				facing = -side
				move_start("e_flask")
				return true
		"flyer":
			facing = -side
			if inside and throw_cd == 0 and dx < 26.0 and absf(p.gy - gy) < 12.0 and gz > 40.0:
				throw_cd = randi_range(210, 320)
				thrown = false
				move_start("e_bomb")
				return true
			if inside and attack_cd == 0 and dx > 70.0 and dx < 210.0 and absf(p.gy - gy) < 7.0 and gz > 40.0 and token_take():
				move_start("e_dive")
				return true
			if throw_cd < 40:
				_glide(p.gx, p.gy)           # elle vient à l'aplomb du joueur pour lâcher sa mine
			else:
				_glide(p.gx + side * 130.0, p.gy if attack_cd < 30 else p.gy + slot_y_off)
			return true
		"raptor":
			facing = -side
			if inside and throw_cd == 0 and dx < 60.0 and absf(p.gy - gy) < 16.0 and p is Player and p.gz < 20.0 and p.invuln <= 0 and _nobody_held():
				spec = "serres"
				spec_t = 0
				talon_at = 0
				victim = null
				throw_cd = 420
				token_release()
				return true
			if inside and attack_cd == 0 and throw_cd > 50 and dx > 60.0 and dx < 260.0 and _kairos_others(["e_laser"]) == 0:
				move_start("e_laser")
				return true
			if throw_cd < 50:
				_glide(p.gx, p.gy, 1.15)
			else:
				_glide(p.gx + side * 150.0, p.gy + slot_y_off)
			return true
	return false


func _nobody_held() -> bool:
	for o in G.game.players:
		if is_instance_valid(o) and o.state == ST.GRABBED:
			return false
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and e is Enemy and e.spec == "serres":
			return false
	return true


## Traqueur : il s'efface dans un éclair, un second éclair annonce où il réapparaît, puis il frappe dans le dos
func _tele_tick(p: Fighter) -> void:
	tele_t -= 1
	state = ST.IDLE
	invuln = maxi(invuln, 2)
	var el := TELE_LEN - tele_t
	if el < 10:
		alpha = 1.0 - el / 10.0
	elif el < 28:
		alpha = 0.0
		if el == 12:
			gx = clampf(p.gx - p.facing * 58.0, G.arena_l + 14, G.arena_r - 14)
			gy = p.gy
			Tech.spawn("blink", self, gx, gy + 1)      # c'est là qu'il faut frapper, ou d'où il faut s'écarter
	else:
		alpha = clampf((el - 28) / 10.0, 0.0, 1.0)
		facing = 1 if p.gx >= gx else -1
	if tele_t == 0:
		alpha = 1.0
		invuln = 0
		move_start("e_rise")


## Pendant un coup : élan, chute, tir
func _kairos_attack() -> void:
	var su: int = move.startup
	var p := pick_player()
	match move.name:
		"e_lunge":
			if mframe == su - 2:
				vx = facing * 6.5
				G.game.fx_dust(gx - facing * 12, gy)
		"e_hpounce":
			if mframe == su:
				Audio.cue("slide", -4.0)
				G.game.fx_dust(gx - facing * 24, gy)
			if mframe >= su and mframe < su + move.active:
				gx = clampf(gx + facing * 6.4, G.arena_l + 14, G.arena_r - 14)
		"e_lowbite":
			if mframe > su and mframe % 9 == 0 and mframe < su + move.active:
				hit_list = []            # elle secoue sa prise : trois petites morsures
		"e_exosmash":
			if mframe == su + 1:
				G.shake = maxf(G.shake, 7.0)
				Audio.cue("metal", 0.0)
				for d in [-1, 1]:
					G.game.fx_dust(gx + d * 40, gy)
				var wv := Projectile.new()
				wv.wave_from(gx + facing * 60, gy, facing, self)
				G.game.world.add_child(wv)
		"e_iai":
			if mframe == su:
				Audio.cue("melee", 0.0)
				G.game.fx_dust(gx - facing * 16, gy)
			if mframe >= su and mframe < su + move.active:
				ghosts.push_front(Vector2(gx, gy))
				if ghosts.size() > 5:
					ghosts.pop_back()
				gx = clampf(gx + facing * 13.0, G.arena_l + 14, G.arena_r - 14)
		"e_duel":
			if mframe < su - 14 and p != null:
				gy += clampf(p.gy - gy, -0.5, 0.5)
			elif mframe == su + DUEL_GAP - 26 and p != null:
				# il fait un pas de côté vers la nouvelle ligne du joueur et réarme le chien
				Tech.spawn("aim", self, gx, gy).shot = 1
				Audio.cue("metal_hit", -12.0)
			elif mframe > su + DUEL_GAP - 26 and mframe < su + DUEL_GAP - 10 and p != null:
				gy += clampf(p.gy - gy, -0.9, 0.9)
		"e_lariat":
			if mframe > 14 and mframe < su:
				vx = 0.0
				if mframe % 8 == 0:
					G.game.fx_dust(gx - facing * 14, gy)      # il gratte le sol avant de s'élancer
			elif mframe >= su and mframe < su + move.active:
				if p != null:
					gy += clampf(p.gy - gy, -0.35, 0.35)
				gx = clampf(gx + facing * 6.2, G.arena_l + 14, G.arena_r - 14)
				if mframe % 7 == 0:
					G.game.fx_dust(gx - facing * 14, gy)
		"e_axe":
			if mframe == su + 1:
				G.shake = maxf(G.shake, 5.0)
				Audio.cue("metal", -6.0)
				G.game.fx_dust(gx + facing * 40, gy)
				var wv := Projectile.new()       # l'onde de choc court au sol : on saute
				wv.wave_from(gx + facing * 52, gy, facing, self)
				G.game.world.add_child(wv)
		"e_drill":
			if mframe > su and mframe % 7 == 0 and mframe < su + move.active:
				hit_list = []            # la mèche tourne : plusieurs petites touches
		"e_moon":
			# lente cloche au-dessus de l'arène ; l'ombre au sol dit où il va tomber
			if mframe >= 16 and mframe <= su:
				var hk := float(mframe - 16) / float(su - 16)
				if mframe == 16:
					G.game.fx_dust(gx, gy)
					Audio.cue("slide", -4.0)
				if mframe < su - 26 and p != null:      # le cercle suit le joueur, puis se fige : il reste une demi-seconde pour sortir
					lock_at = lock_at.move_toward(Vector2(p.gx, p.gy), 3.2)
				gx = clampf(lerpf(hop_a.x, lock_at.x - facing * 46.0, hk), G.arena_l + 14, G.arena_r - 14)
				gy = lerpf(hop_a.y, lock_at.y, hk)
				gz = sin(PI * pow(hk, 1.35)) * 92.0
			elif mframe == su + 1:
				gz = 0.0
				G.shake = maxf(G.shake, 7.0)
				Audio.cue("metal", 0.0)
				for d in [-1, 1]:
					G.game.fx_dust(gx + d * 34, gy)
		"e_missiles":
			var k := mframe - su
			if k >= 0 and k < 32 and k % 8 == 0:
				# la première sur le joueur, les autres autour : il reste toujours un passage
				var i := k / 8
				Audio.cue("shotgun", -8.0, 0.3)
				G.game.fx_dust(gx - facing * 20, gy)
				if p != null:
					var bd := G.band(p.gx, p.gy)
					var r := Tech.spawn("rocket", self, clampf(p.gx + [0.0, 74.0, -74.0, 20.0][i], G.arena_l + 20, G.arena_r - 20), clampf(p.gy + [0.0, -16.0, 14.0, 24.0][i], bd.x + 6, bd.y - 4))
					r.t = -10
		"e_snipe":
			if mframe < su - 18 and p != null:
				gy += clampf(p.gy - gy, -0.45, 0.45)       # elle suit la cible, puis se fige avant de tirer
			elif mframe == su + 1:
				vx = -facing * 2.2
		"e_flask":
			if mframe >= su and not thrown and p != null:
				thrown = true
				var f := Tech.spawn("flask", self, gx + facing * 30.0, gy, 74.0)
				f.lob(p.gx + randf_range(-10, 10), p.gy, 40.0)
		"e_heal":
			if mframe >= su and not thrown:
				thrown = true
				if is_instance_valid(hook_target):
					var f := Tech.spawn("heal", self, gx + facing * 30.0, gy, 74.0)
					f.ally = hook_target
					f.lob(hook_target.gx, hook_target.gy, 34.0)
				hook_target = null
		"e_bomb":
			if mframe >= su and not thrown:
				thrown = true
				Tech.spawn("mine", self, gx + facing * 14.0, gy + 1.0, gz + 40.0)
		"e_dive":
			# elle se ramasse en l'air, plonge pied en avant, puis reste un instant au ras du sol
			if mframe <= su:
				gz = move_toward(gz, 70.0, 0.9)
			elif mframe <= su + move.active:
				gx = clampf(gx + facing * 6.6, G.arena_l + 14, G.arena_r - 14)
				gz = maxf(6.0, gz - 3.6)
				if mframe == su + 1:
					Audio.cue("slide", -3.0)
			else:
				gz = move_toward(gz, 4.0, 2.0)
		"e_laser":
			if mframe < su - 16 and p != null:
				lock_at = Vector2(p.gx, p.gy)
			elif mframe == su + 1:
				var z := Tech.spawn("zap", self, lock_at.x, lock_at.y)
				z.from = Vector2(gx + facing * 16.0 - lock_at.x, gy - gz - 18.0 - lock_at.y)


## Rapace : il se place au-dessus du héros, plonge, l'emporte dans ses serres et le lâche au milieu des siens
func _talon_tick(p: Fighter) -> void:
	const WARN := 34
	const DIVE := 48
	pose = ["attack", mini(5, spec_t / 6)]
	if talon_at == 0:
		if spec_t <= WARN:
			gz = move_toward(gz, 104.0, 1.4)
			if p != null and spec_t < WARN - 8:
				gx += clampf(p.gx - gx, -2.6, 2.6)
				gy += clampf(p.gy - gy, -1.6, 1.6)
			return
		if spec_t <= DIVE:
			gz = move_toward(gz, 62.0, 5.0)
			var v := p as Player
			if spec_t > WARN + 4 and v != null and absf(v.gx - gx) < 24.0 and absf(v.gy - gy) < 13.0 and v.gz < 46.0 and v.invuln <= 0 and v.state in [ST.IDLE, ST.WALK, ST.ATTACK, ST.HITSTUN, ST.JUMP, ST.LAND, ST.TAUNT]:
				victim = v
				talon_at = spec_t
				v.seized_by(self)
				Audio.cue("metal", -3.0)
				G.shake = maxf(G.shake, 3.0)
				talon_x = _talon_drop()
				vstat.serres = vstat.get("serres", 0) + 1
			return
		# raté : il reste bas un moment, à portée de poing
		pose = ["attack", 6 + (spec_t / 12) % 2]
		gz = move_toward(gz, 26.0, 3.0)
		if spec_t > DIVE + 55:
			_talon_end(randi_range(260, 380))
		return
	pose = ["grab", (spec_t / 5) % 8]
	if victim == null:
		if spec_t > talon_at + 24:
			_talon_end(randi_range(520, 700))
		return
	if not is_instance_valid(victim) or victim.state != ST.GRABBED:
		_talon_end(randi_range(420, 560))
		return
	var el := spec_t - talon_at
	gz = move_toward(gz, 172.0, 2.4)
	if el > 26:
		facing = 1 if talon_x >= gx else -1
		gx = move_toward(gx, talon_x, 3.0)
	gx += sin(spec_t * 0.8) * (0.5 + 0.12 * victim.struggle)      # plus on se débat, plus il tangue
	victim.gx = gx
	victim.gy = gy + 1.0
	victim.gz = maxf(0.0, gz - 74.0)
	if el > 60 and (absf(gx - talon_x) < 4.0 or el > 170):
		var v := victim
		victim = null
		talon_at = spec_t
		v.tossed(gy, facing)
		G.game.fx_text(gx, gy, gz + 40.0, "LIVRAISON !", Color(0.6, 1.0, 0.6))
		for e in get_tree().get_nodes_in_group("enemies"):
			if e != self and e is Enemy and absf(e.gx - gx) < 150.0:
				e.attack_cd = mini(e.attack_cd, 30)


func _talon_end(cd: int) -> void:
	victim = null
	spec = ""
	pose = []
	throw_cd = cd
	attack_cd = maxi(attack_cd, 50)


## Au milieu du plus gros groupe d'ennemis, sinon à l'autre bout de l'arène
func _talon_drop() -> float:
	var best := G.arena_l + 70.0 if gx > (G.arena_l + G.arena_r) * 0.5 else G.arena_r - 70.0
	var top := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == self or not (e is Enemy) or e.hp <= 0 or e.gz > 10.0 or absf(e.gx - gx) < 90.0:
			continue
		var n := 0
		for o in get_tree().get_nodes_in_group("enemies"):
			n += 1 if o != self and absf(o.gx - e.gx) < 90.0 else 0
		if n > top:
			top = n
			best = e.gx
	return clampf(best, G.arena_l + 40, G.arena_r - 40)


# ------------------------------------------------------------------ Rail, le Roi du Tunnel
## Il se bat avec un rail arraché à la voie : il l'électrise, siffle les rames, charge lance en avant. À mi-vie, il enrage.
func _rail_tick(p: Fighter) -> bool:
	if rage_t > 0:
		rage_t -= 1
		anim += 1
		vx = 0.0
		state = ST.IDLE
		invuln = maxi(invuln, 2)
		if rage_t == int(RAGE_LEN * 0.55):
			Audio.cue("metal", 2.0)
			G.shake = maxf(G.shake, 6.0)
		if rage_t == 0:
			armor = 4
			attack_cd = 10
			spec_cd = 20
			spec_last = "sifflet"      # il commence par électriser le sol
		return true
	if not rage and hp < hp_max * 0.5:
		rage = true
		rage_t = RAGE_LEN
		spd *= 1.25
		vstat.phase = 2
		token_release()
		G.game.fx_text(gx, gy - 4, 90, "LE COURANT, C'EST MOI !", Color(0.55, 0.85, 1.0), true)
		return true
	if Engine.get_physics_frames() % (70 if rage else 100) == 0:
		armor = mini(armor + 1, 4 if rage else 3)
	if p == null or p.state == ST.DEAD or entering:
		return false
	var tr: Trains = G.game.trains
	if tr != null and tr.danger(gx, gy) and move == null:
		# il connaît ses rames : il quitte la voie
		gy = move_toward(gy, tr.safe_y(gx, gy), spd * 0.9)
	if _spec_pick(["volt", "sifflet", "passages", "bond"], p):
		return true
	summon_cd -= 1
	if summon_cd <= 0 and get_tree().get_nodes_in_group("enemies").size() < 3:
		summon_cd = randi_range(800, 1100)
		G.game.fx_text(gx, gy - 4, 78, "LES GARS, ON DESCEND !", Color(1.0, 0.82, 0.3))
		_summon()
	if slam_cd <= 0 and absf(p.gx - gx) < 190 and absf(p.gy - gy) < 30:
		slam_cd = randi_range(200, 320)
		facing = 1 if p.gx >= gx else -1
		token_release()
		move_start("e_railslam")
		return true
	slam_cd -= 1
	if attack_cd == 0 and not has_token and absf(p.gx - gx) < 240:
		G.tokens -= 1
		has_token = true
	return false


## Troisième rail : il plante son rail dans le sol ; deux couloirs sur trois s'électrisent, le dernier est sûr
func _volt_tick(p: Fighter) -> void:
	const WAIT := 62
	pose = ["slam", clampi(spec_t / 6, 0, 5) if spec_t < 38 else clampi(6 + (spec_t - 38) / 4, 6, 13)]
	if spec_t == 42:
		Audio.cue("metal", 2.0)
		G.shake = maxf(G.shake, 6.0)
		var bd := G.band((G.arena_l + G.arena_r) * 0.5, gy)
		var h := (bd.y - bd.x) / 3.0
		var ok := randi() % 3
		if spec_n > 0 and p != null and ok == clampi(int((p.gy - bd.x) / h), 0, 2):
			ok = (ok + 1 + randi() % 2) % 3       # la seconde décharge oblige à bouger
		for i in 3:
			if i != ok:
				_hazard().volt(bd.x + i * h, bd.x + (i + 1) * h, WAIT, self)
		vstat.volts = vstat.get("volts", 0) + 1
	if spec_t == 42 + WAIT + 34:
		spec_n += 1
		if spec_n < (3 if rage else 2):
			spec_t = 20
		else:
			_spec_end(170, 250, 40)


## Il siffle : une rame arrive sur une voie (les deux, l'une après l'autre, quand il enrage)
func _whistle_tick(p: Fighter) -> void:
	pose = _over("order", clampf(spec_t / 86.0, 0.0, 0.99))
	if spec_t == 34:
		Audio.cue("slide", 2.0)
		var tr: Trains = G.game.trains
		var l: Array = tr.here() if tr != null else []
		if not l.is_empty():
			# la voie la plus proche du héros
			var py: float = p.gy if p != null else gy
			l.sort_custom(func(a, b): return absf((float(tr.tracks[a].y0) + float(tr.tracks[a].y1)) * 0.5 - py) < absf((float(tr.tracks[b].y0) + float(tr.tracks[b].y1)) * 0.5 - py))
			tr.call_train(l[0], self)
			if rage and l.size() > 1:
				tr.call_train(l[1], self)
				tr.tracks[l[1]].t += 95
			vstat.rames = vstat.get("rames", 0) + 1
	if spec_t > 86:
		_spec_end(150, 230, 10)


## Pris par une rame : même le roi vacille
func train_hit(d: int) -> void:
	_spec_stop()
	token_release()
	move = null
	hp = maxi(1, hp - 70)
	hit_flash = 10
	hshake = 16
	armor = 0
	invuln = 0
	state = ST.HITSTUN
	stun = 80
	vx = d * 7.0
	gy = G.game.trains.safe_y(gx, gy)
	G.shake = maxf(G.shake, 8.0)
	Audio.cue("metal_break", 2.0)
	G.game.fx_spark(gx, gy + 1, 50, true, self)
	G.game.fx_text(gx, gy - 4, 90, "ÉCRASÉ PAR SA RAME !", Color(1.0, 0.85, 0.35), true)
	if G.demo:
		print("[rame] le boss se fait prendre")


# ------------------------------------------------------------------ l'Éclat avalé par Don Aurelio
const POWER_LEN := 600       # dix secondes
const POWER_SIZE := 1.24     # taille gagnée
var power_t := 0             # images de puissance restantes
var power_k := 1.0           # taille actuelle
var power_msg := 0


## Il grandit pendant qu'il se change en or ; quand l'Éclat s'éteint, il rapetisse et reste sonné
func _power_tick() -> void:
	if not kind.begins_with("aurelio"):
		return
	power_msg = maxi(0, power_msg - 1)
	var goal := POWER_SIZE if power_t > 0 or (kind == "aurelio" and rage_t > 0 and rage_t < RAGE_LEN / 3) else 1.0
	if power_k != goal and hp > 0:
		var k := move_toward(power_k, goal, 0.008)
		var r := k / power_k
		power_k = k
		vis_scale *= r
		body_w *= r
		body_h *= r
		reach *= r
	if power_t <= 0 or hp <= 0:
		return
	power_t -= 1
	if power_t % 16 == 0:
		G.game.fx_dust(gx + randf_range(-20, 20), gy)
	if power_t == 0:
		_spec_stop()
		move = null
		token_release()
		armor = 0
		gz = 0.0
		vx = 0.0
		invuln = 0
		state = ST.HITSTUN
		stun = 80
		G.shake = maxf(G.shake, 5.0)
		Audio.cue("metal_break", 0.0)
		G.game.fx_text(gx, gy - 4, 90, "L'ÉCLAT S'ÉTEINT !", Color(0.45, 0.95, 0.9), true)


# ------------------------------------------------------------------ coups spéciaux des boss (Varron, Don Aurelio)
var spec := ""               # coup spécial en cours
var spec_t := 0
var spec_n := 0
var spec_cd := 110           # images avant le prochain
var spec_last := ""
var spec_from := Vector2.ZERO
var spec_to := Vector2.ZERO
var spec_hit := {}
var pose: Array = []         # image imposée pendant le coup spécial
var combo_n := 0


## Tire un coup spécial (jamais deux fois le même de suite)
func _spec_pick(pool: Array, p: Fighter) -> bool:
	if spec_cd > 0:
		return false
	var c: Array = pool.filter(func(n): return n != spec_last)
	var n: String = c[randi() % c.size()]
	if n == "rafale":
		# estocades en rafale : il lui faut la bonne ligne
		if absf(p.gy - gy) > 10.0 or absf(p.gx - gx) > 230.0:
			return false
		spec_last = n
		spec_cd = randi_range(130, 190)
		facing = 1 if p.gx >= gx else -1
		combo_n = 0
		vstat.rafale = vstat.get("rafale", 0) + 1
		G.game.fx_text(gx, gy - 4, 78, "EN GARDE !", Color(1.0, 0.82, 0.3))
		move_start("e_thrust2")
		return true
	if n == "eventail":
		spec_last = n
		spec_cd = randi_range(110, 170)
		facing = 1 if p.gx >= gx else -1
		vstat.eventail = vstat.get("eventail", 0) + 1
		thrown = false
		move_start("e_fan")
		return true
	token_release()
	spec = n
	spec_last = n
	spec_t = 0
	spec_n = 0
	spec_hit.clear()
	vx = 0.0
	facing = 1 if p.gx >= gx else -1
	vstat[n] = vstat.get(n, 0) + 1
	var line: String = {"bouclier": "ATTRAPE !", "testudo": "VIENS DONC !", "passages": "TROIS PASSAGES !" if kind == "varron2" else "TOUT SUR MOI !",
		"bond": "À GENOUX !" if kind == "varron2" else "LINGOT !", "javelots": "PEUPLE, TES JAVELOTS !", "pieces": "JACKPOT !", "roulette": "FAITES VOS JEUX !", "volt": "TROISIÈME RAIL !", "sifflet": "EN VOITURE !"}[n]
	if kind == "rail" and n in ["passages", "bond"]:
		line = "TERMINUS !" if n == "bond" else "DÉGAGEZ LA VOIE !"
	G.game.fx_text(gx, gy - 4, 78, line, Color(1.0, 0.82, 0.3))
	return true


## Saut par-dessus le vide des ascenseurs jumeaux
const HOP_LEN := 34
var hop_t := 0
var hop_a := Vector2.ZERO
var hop_b := Vector2.ZERO


func hop_to(x: float) -> void:
	token_release()
	hop_t = HOP_LEN
	hop_a = Vector2(gx, gy)
	hop_b = Vector2(x, gy)
	facing = 1 if x > gx else -1
	vx = 0.0
	Audio.cue("slide", -10.0)
	G.game.fx_dust(gx, gy)


func _spec_stop() -> void:
	spec = ""
	pose = []
	spec_cd = maxi(spec_cd, 80 if kind == "aurelio2" or rage else 150)


func _spec_end(cd0: int, cd1: int, rest: int) -> void:
	spec = ""
	pose = []
	gz = 0.0
	var q := 0.5 if kind == "aurelio2" else 0.6 if rage else 1.0      # la statue d'or ne laisse presque aucun répit
	spec_cd = int(randi_range(cd0, cd1) * q)
	attack_cd = maxi(attack_cd, int(rest * q))


func _hazard() -> BossHazard:
	var h := BossHazard.new()
	G.game.world.add_child(h)
	return h


## Les coups qui s'enchaînent (true : le suivant est parti)
func _boss_chain(done: String) -> bool:
	if hp <= 0:
		return false
	var p := pick_player()
	if p == null or p.state == ST.DEAD:
		return false
	combo_n += 1
	var near := absf(p.gx - gx) < reach + 40.0 and absf(p.gy - gy) < 26.0
	var nx := ""
	if done == "e_railswing" and near and randf() < (0.7 if rage else 0.45):
		nx = "e_railthrust"
	elif done == "e_railthrust" and near and rage and randf() < 0.5:
		nx = "e_railslam"
	elif done == "e_rslash" and near and randf() < 0.6:
		nx = "e_rthrust"
	elif done == "e_ppunch" and near and randf() < 0.6:
		nx = "e_pback"
	elif done == "e_pback" and near and is_instance_valid(regent) and regent.act > 1 and randf() < 0.6:
		nx = "e_pupper"
	elif done == "e_rthrust" and near and is_instance_valid(regent) and regent.act > 1 and randf() < 0.45:
		nx = "e_rslash"
	elif done == "e_vslash" and near and randf() < 0.5:
		nx = "e_vslash2"
	elif done == "e_thrust" and near and randf() < 0.4:
		nx = "e_thrust2"
	elif done == "e_thrust2":
		nx = "e_thrust2" if combo_n < 2 else "e_thrust3"
	elif done == "e_gslam2" and combo_n < 3:
		nx = "e_gslam2"
	elif done == "e_gslam" and randf() < 0.35:
		nx = "e_gslam2"
		combo_n = 1
	if nx == "":
		return false
	facing = 1 if p.gx >= gx else -1
	gy = lerpf(gy, p.gy, 0.45)       # il corrige sa ligne entre deux coups, sans être infaillible
	move_start(nx)
	return true


func _spec_tick(p: Fighter) -> void:
	spec_t += 1
	anim += 1
	vx = 0.0
	state = ST.IDLE
	match spec:
		"bouclier":
			# il arme, lance son bouclier : sans lui, il est à découvert jusqu'à son retour
			if spec_t < 34:
				pose = ["rage", mini(4, spec_t / 7)]
			elif spec_t == 34:
				pose = ["rage", 5]
				guard = 0
				guard_cd = 9999
				Audio.cue("sword", 0.0)
				_hazard().shield(gx + facing * 24.0, gy, facing, p.gy if p != null else gy, self)
			else:
				guard = 0
				guard_cd = 9999
				pose = ["rage", 6 + int(4.5 + 4.5 * sin(spec_t * 0.07))]
				if p != null:
					facing = 1 if p.gx >= gx else -1
				if spec_t > 480:
					shield_catch()
		"testudo":
			# garde piégée : frapper de face déclenche la riposte ; il faut le contourner ou attendre
			pose = ["block", mini(6, spec_t / 3)]
			if p != null and spec_t % 34 == 0:
				facing = 1 if p.gx >= gx else -1
			if spec_t > 125:
				_spec_end(190, 280, 40)
		"javelots", "pieces":
			_rain_tick(p)
		"passages":
			_pass_tick(p)
		"bond":
			_leap_tick(p)
		"roulette":
			_roulette_tick(p)
		"volt":
			_volt_tick(p)
		"voie":
			_seize_tick()
		"serres":
			_talon_tick(p)
		"sifflet":
			_whistle_tick(p)
		_:
			if is_instance_valid(regent):
				regent.spec_tick(p)


## Pluie annoncée au sol : sous chaque joueur, puis autour
func _rain_tick(p: Fighter) -> void:
	var gold := spec == "pieces"
	if kind == "aurelio":
		pose = _over("order", clampf(spec_t / 70.0, 0.0, 0.99))
	elif kind == "varron2":
		pose = ["rage", 20 + (spec_t / 8) % 8] if _anims[kind].has("rage") else _fr("idle", anim, true)
	elif kind == "varron":
		pose = ["attack", clampi(spec_t / 6, 0, 5)]
	else:
		pose = ["attack", clampi(spec_t / 5, 0, 7)]
	var second := kind.ends_with("2")
	var waves := 4 if second else 3
	if spec_t >= 24 and (spec_t - 24) % 26 == 0 and spec_n < waves:
		spec_n += 1
		var k := "coin" if gold else "spear"
		for pl in G.game.players:
			if is_instance_valid(pl) and pl.state != ST.DEAD:
				_hazard().drop(k, pl.gx + pl.vx * 10.0, pl.gy, 50, self)
		for i in (4 if second else 3):
			var x := clampf(G.arena_l + (i + randf_range(0.15, 0.85)) * (G.arena_r - G.arena_l) / (4.0 if second else 3.0), G.arena_l + 30.0, G.arena_r - 30.0)
			var b := G.band(x, gy)
			_hazard().drop(k, x, randf_range(b.x + 8.0, b.y - 6.0), 50 + randi_range(0, 14), self)
	if spec_t > 24 + 26 * waves + 16:
		_spec_end(170, 250, 26)


## Il sort de l'écran et traverse l'arène d'un bord à l'autre, trois fois ; le couloir s'allume avant chaque passage
func _pass_tick(p: Fighter) -> void:
	invuln = maxi(invuln, 2)
	if spec_n == 0 and spec_t <= 1:
		spec_from.x = gx
	gx = spec_from.x
	var speed := 10.5 if kind == "varron2" else 9.0
	var run: Array = ["walk", (anim / 2) % int(_anims[kind]["walk"].frames)]
	var rush: bool = _anims[kind].has("charge")      # vraie course de charge (Higgsfield), dès qu'elle est livrée
	if rush:
		run = _fr("charge", anim, true)
	if spec_n == 0:
		# il prend son élan et sort par le bord le plus proche
		if spec_t < 22:
			pose = _fr("idle", anim, true)
			return
		facing = 1 if gx > (G.arena_l + G.arena_r) * 0.5 else -1
		gx += facing * speed * 0.8
		spec_from.x = gx
		pose = run
		if gx < G.arena_l - 70.0 or gx > G.arena_r + 70.0:
			spec_n = 1
			spec_t = 0
		return
	const WAIT := 44
	if spec_t == 1:
		facing = 1 if gx < (G.arena_l + G.arena_r) * 0.5 else -1
		gy = clampf(p.gy if p != null else gy, G.band(G.arena_l + 40.0, gy).x + 6.0, G.band(G.arena_l + 40.0, gy).y - 4.0)
		spec_hit.clear()
		_hazard().lane(gy, facing, WAIT, self)
	if spec_t < WAIT:
		return
	if spec_t == WAIT:
		Audio.cue("sword", 2.0)
		Audio.cue("slide", -4.0)
	gx += facing * speed
	spec_from.x = gx
	ghosts.push_front(Vector2(gx - facing * 8.0, gy))
	if ghosts.size() > 5:
		ghosts.pop_back()
	pose = ["attack", 7 + (anim / 3) % 4] if kind == "varron2" and not rush else run
	if anim % 3 == 0:
		G.game.fx_dust(gx - facing * 16.0, gy)
	hit_list = spec_hit.keys()
	var hb_m: Dictionary = Moves.get_move("e_pass")
	if attack_check(hb_m) > 0:
		for q in hit_list:
			spec_hit[q] = true
	if spec_n >= 3 and signf((G.arena_l + G.arena_r) * 0.5 - gx) != float(facing):
		# dernier passage : il freine au centre, à bout de souffle, c'est le moment de frapper
		G.game.fx_dust(gx, gy)
		ghosts.clear()
		invuln = 0
		_spec_end(230, 320, 60)
		state = ST.HITSTUN
		stun = 46
		vx = facing * 3.0
	elif gx < G.arena_l - 80.0 or gx > G.arena_r + 80.0:
		spec_n += 1
		spec_t = 0


## Bond : il s'élève hors de l'écran, son ombre suit la cible, puis il s'écrase
func _leap_tick(p: Fighter) -> void:
	const UP := 26
	const HANG := 44
	var gold := kind == "aurelio2"
	var ra := kind == "rail"
	if spec_t <= 16:
		pose = ["leap", mini(4, spec_t / 4)] if ra else ["attack", 2 + spec_t / 6]
		return
	invuln = maxi(invuln, 2)
	var t := spec_t - 16
	if t == 1:
		G.game.fx_dust(gx - 10, gy)
		G.game.fx_dust(gx + 10, gy)
		Audio.cue("slide", -2.0)
	if t <= UP:
		gz = 420.0 * pow(float(t) / UP, 1.6)
		pose = ["leap", 6] if ra else ["attack", 5]
	elif t <= UP + HANG:
		gz = 420.0
		if p != null and t < UP + HANG - 16:
			gx = lerpf(gx, p.gx, 0.16)
			gy = lerpf(gy, p.gy, 0.16)
		gx = clampf(gx, G.arena_l + 40.0, G.arena_r - 40.0)
		if t == UP + 14:
			facing = 1 if p != null and p.gx >= gx else -1
	else:
		pose = ["leap", 9 if gz > 60.0 else 10] if ra else ["attack", 6 if kind == "varron2" else 8]
		gz = maxf(0.0, 420.0 * (1.0 - pow(float(t - UP - HANG) / 11.0, 1.4)))
		if gz <= 0.0:
			_quake(gold)
			spec_n += 1
			invuln = 0
			if gold and spec_n < 2:
				spec_t = 17       # le lingot rebondit : un second bond aussitôt
				return
			_spec_end(200, 290, 70)
			state = ST.HITSTUN
			stun = 34
			vx = 0.0


func _quake(gold: bool) -> void:
	G.shake = maxf(G.shake, 9.0)
	Audio.cue("metal", 2.0)
	for i in 5:
		G.game.fx_dust(gx + (i - 2) * 22.0, gy + (i % 2) * 6.0)
	var w: Fx = G.game._fx("wave", gx, gy, 0, 22)
	if w != null:
		w.gold = gold
	for pl in G.game.players:
		if not is_instance_valid(pl) or pl.invuln > 0 or pl.gz > 24.0 or pl.state in [ST.DEAD, ST.KNOCKDOWN, ST.AIRBORNE, ST.GETUP]:
			continue
		var d := Vector2((pl.gx - gx) / 62.0, (pl.gy - gy) / 22.0)
		if d.length_squared() < 1.0:
			pl.take_hit(self, Moves.get_move("e_quake"))
			G.game.fx_spark(pl.gx, pl.gy + 1, 24, true, pl)
	for d in [-1, 1]:
		var wv := Projectile.new()
		wv.wave_from(gx + d * 40, gy, d, self)
		wv.gold = gold
		G.game.world.add_child(wv)


## Rouge ou noir : le sol devient tapis de roulette ; la couleur annoncée explose, puis l'autre, plus vite
func _roulette_tick(_p: Fighter) -> void:
	const N := 8
	var red := spec_n % 2 == 0
	pose = ["attack", clampi(spec_t / 6, 0, 7) if spec_t < 74 else 9]
	var wait: int = [80, 58, 50][mini(spec_n, 2)]
	if spec_t == 10:
		var bd := G.band((G.arena_l + G.arena_r) * 0.5, gy)
		var w := (G.arena_r - G.arena_l) / N
		for i in N:
			var is_red := i % 2 == 0
			_hazard().roulette(G.arena_l + i * w, G.arena_l + (i + 1) * w, bd, is_red, is_red == red, wait, self)
		G.game.fx_text((G.arena_l + G.arena_r) * 0.5, gy - 4, 120, "ROUGE PERD !" if red else "NOIR PERD !", Color(1.0, 0.35, 0.3) if red else Color(0.75, 0.78, 0.95))
		Audio.cue("metal", -6.0)
	if spec_t == 10 + wait:
		Audio.cue("metal_break", 0.0)
	if spec_t > 10 + wait + 14:
		spec_n += 1
		spec_t = 0
		if spec_n >= 3:
			_spec_end(240, 330, 50)


## Le bouclier rentre dans sa main
func shield_catch() -> void:
	if spec == "bouclier":
		guard = guard_max
		guard_cd = 0
		Audio.cue("metal", -4.0)
		_spec_end(200, 290, 24)


## Un joueur lui a renvoyé son bouclier : pris en pleine face, garde brisée
func shield_back(by: Fighter, dir: float) -> void:
	var f := by.facing
	by.facing = int(dir) if dir != 0.0 else by.facing
	spec = ""
	pose = []
	spec_cd = 260
	guard = 0
	guard_cd = 240
	vstat.renvoi = vstat.get("renvoi", 0) + 1
	armor = 0
	take_hit(by, Moves.get_move("p_shield_back"))
	by.facing = f
	G.combo += 1
	G.combo_timer = G.COMBO_WINDOW
	G.game.fx_spark(gx, gy + 1, body_h * 0.6, true, self)
	G.game.fx_text(gx, gy - 4, 82, "EN PLEIN CASQUE !", Color(1.0, 0.85, 0.35))


## Bouclier : un coup ordinaire venu de face est arrêté ; un coup sauté, lourd ou dans le dos passe
func _shield_stops(att: Fighter, m: Dictionary, heavy: bool) -> bool:
	if spec == "testudo" and spec_t > 14 and hp > 0 and att != null and not m.get("super_hit", false):
		if signf(att.gx - gx) == float(facing) or absf(att.gx - gx) <= 4.0:
			# il n'attendait que ça : le coup est paré et la riposte part aussitôt
			Audio.cue("metal", 1.0)
			G.shake = maxf(G.shake, 4.0)
			G.game.fx_spark(gx + facing * 26.0, gy + 1, 50.0, true)
			_spec_stop()
			spec_cd = randi_range(200, 300)
			vstat.riposte = vstat.get("riposte", 0) + 1
			move_start("e_vriposte")
			hitstop = 4
			return true
	if guard <= 0 or (heavy and kind != "vault") or hp <= 0 or att == null or not (state in [ST.IDLE, ST.WALK]):
		return false
	if signf(att.gx - gx) != float(facing) and absf(att.gx - gx) > 4.0:
		return false
	if att.team == 0:
		last_hitter = att
	hp = maxi(1, hp - 1)
	guard -= 2 if heavy and guard > 1 else 1      # la porte du Coffre arrête même les coups lourds, mais ils la fatiguent
	guard_cd = 210
	hitstop = mini(int(m.hitstop), 5)
	hshake = 6
	block_t = BLOCK_LEN
	vstat.garde += 1
	Audio.cue("metal", -5.0)
	if guard == 0:
		# garde brisée : il titube, c'est le moment de frapper
		block_t = 0
		vstat.brisee += 1
		token_release()
		state = ST.HITSTUN
		stun = 55
		vx = -facing * 2.0
		if kind == "guard":
			# le bouclier d'énergie éclate ; il lui faut un moment pour le rallumer
			stun = 95
			guard_cd = 110
			for i in 6:
				G.game.fx_spark(gx + facing * (24.0 + (i % 3) * 7.0), gy + 1, 20.0 + i * 12.0, i % 2 == 0, self)
		G.shake = maxf(G.shake, 3.0)
		G.game.fx_text(gx, gy - 4, 70, "GARDE BRISÉE !", Color(1.0, 0.85, 0.35))
	return true


## Ancre lancée : la chaîne file droit devant ; le premier joueur sur sa ligne est harponné et ramené à ses pieds
func _chook_tick() -> void:
	var su: int = move.startup
	var el := mframe - su
	if el < 0 or el > move.active:
		return
	var reach_now := minf(1.0, el / 8.0) * 220.0
	if hook_target == null and el <= 12:
		for pl in G.game.players:
			if not is_instance_valid(pl) or pl.invuln > 0 or pl.gz > 30.0 or pl.state in [ST.DEAD, ST.KNOCKDOWN, ST.AIRBORNE]:
				continue
			var d: float = (pl.gx - gx) * facing
			if d > 20.0 and d < reach_now and absf(pl.gy - gy) < G.DEPTH_TOL + 6:
				hook_target = pl
				pl.take_hit(self, Moves.get_move("e_chook_hit"))
				G.game.fx_spark(pl.gx, pl.gy + 1, 40, true, pl)
				Audio.cue("metal", -4.0)
				break
	if hook_target != null and is_instance_valid(hook_target) and hook_target.state == ST.HITSTUN:
		# il tire sur la chaîne : la cible glisse jusqu'à lui, toujours sonnée
		var tx := gx + facing * 46.0
		hook_target.gx += clampf(tx - hook_target.gx, -5.0, 5.0)
		hook_target.gy += clampf(gy - hook_target.gy, -1.5, 1.5)
		hook_target.stun = maxi(hook_target.stun, 12)
		hook_target.vx = 0.0


## Change de planche en cours de combat (couteau perdu, motard tombé de sa moto)
func _set_kind(k: String) -> void:
	preload_kind(k)
	kind = k


## Il attend hors du combat : au téléphone dans la cabine, ou adossé au mur
func lurk_start(mode: String) -> void:
	lurk = mode
	lurk_out = 0
	state = ST.IDLE
	entering = false
	remove_from_group("enemies")
	facing = -1 if mode == "phone" else 1


## Il entre dans le combat : raccroche (cabine) ou se décolle du mur (embuscade)
func lurk_wake() -> void:
	if lurk == "" or lurk_out > 0:
		return
	lurk_out = 56 if lurk == "phone" else 40
	if G.game != null and G.game.street != null and lurk == "phone":
		G.game.street.release_booth(gx)


func _lurk_tick() -> void:
	anim += 1
	if lurk_out > 0:
		lurk_out -= 1
		if lurk_out == 0:
			lurk = ""
			add_to_group("enemies")
			attack_cd = 10
		return
	if lurk == "lean":
		# il laisse passer le joueur, puis l'attaque dans le dos
		for p in G.game.alive_players():
			if p.gx > gx + 26.0 or (absf(p.gx - gx) < 30.0 and absf(p.gy - gy) < 30.0):
				facing = 1 if p.gx >= gx else -1
				lurk_wake()
				break


## Motard en selle : il fait rugir le moteur au bord de l'écran, puis traverse l'arène en fonçant
func _ride_tick(p: Fighter) -> void:
	anim += 1
	if ride_phase == 0:
		state = ST.IDLE
		timer -= 1
		if skid_t > 0:
			skid_t += 1
		facing = 1 if gx < (G.arena_l + G.arena_r) * 0.5 else -1
		if p != null:
			ride_ty = clampf(p.gy, G.band(gx, gy).x + 6, G.band(gx, gy).y - 6)
		if timer <= 0:
			ride_phase = 1
			ride_hits = []
			if G.game != null:
				G.game.fx_dust(gx - facing * 20, gy)
		return
	state = ST.WALK
	skid_t = 0
	gx += facing * (5.4 if queen else 4.6)
	gy += clampf(ride_ty - gy, -0.9, 0.9)
	if anim % 5 == 0:
		G.game.fx_dust(gx - facing * 26, gy)
	# la moto renverse tout ce qu'elle percute
	for t in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(t) or t in ride_hits or t.invuln > 0 or t.gz > 24.0:
			continue
		if t.state in [ST.DEAD, ST.KNOCKDOWN, ST.AIRBORNE]:
			continue
		if absf(t.gx - (gx + facing * 14.0)) < 30.0 and absf(t.gy - gy) < G.DEPTH_TOL + 2:
			ride_hits.append(t)
			t.take_hit(self, Moves.get_move("e_ride"))
			G.game.fx_spark(t.gx, t.gy + 1, 30, true, t)
			G.shake = maxf(G.shake, 4.0)
	# la Reine freine en dérapage avant le bord et reste là à faire rugir le moteur : c'est le moment de la frapper
	var edge := -70.0 if queen else 50.0
	if (facing > 0 and gx > G.arena_r + edge) or (facing < 0 and gx < G.arena_l - edge):
		ride_phase = 0
		timer = randi_range(40, 70)
		if queen:
			timer = randi_range(80, 110)
			skid_t = 1
			G.game.fx_dust(gx, gy)
			G.game.fx_dust(gx + facing * 12, gy)
			passes += 1
			# toutes les deux traversées, elle siffle un renfort de la Meute (au plus 3 sur l'écran)
			if passes % 2 == 0 and G.game != null and get_tree().get_nodes_in_group("enemies").size() < 4:
				G.game.spawn_enemy(["biker", "knife", "molotov"][randi() % 3])


func take_hit(att: Fighter, m: Dictionary) -> void:
	if fall_on:
		return
	var st := state
	var mv0 = move
	var mf := mframe
	var vx0 := vx
	var f0 := facing
	var heavy: bool = att.gz > 8.0 or m.get("launch_vz", 0.0) > 0.0 or m.get("super_hit", false)
	if _shield_stops(att, m, heavy):
		return
	if kind == "vault" and guard > 0 and st in [ST.IDLE, ST.WALK] and hp > 0:
		# pris à revers : ça fait bien plus mal
		m = m.duplicate()
		m["dmg"] = roundi(int(m.dmg) * 1.6)
		G.game.fx_text(gx, gy - 4, 70, "DANS LE DOS !", Color(1.0, 0.85, 0.35))
	if is_instance_valid(regent) and regent is Marius:
		m = regent.filter_hit(m)
	if power_t > 0:
		# gavé d'Éclat : les coups ricochent, il ne bronche pas ; seuls les supers l'entament un peu
		m = m.duplicate()
		m["dmg"] = maxi(1, roundi(int(m.dmg) * (0.25 if m.get("super_hit", false) else 0.08)))
		var gz0 := gz
		var vz0 := vz
		var stun0 := stun
		super(att, m)
		if hp > 0:
			state = st
			move = mv0
			mframe = mf
			vx = vx0
			vz = vz0
			gz = gz0
			stun = stun0
			facing = f0
			if power_msg == 0:
				power_msg = 90
				Audio.cue("metal", 0.0)
				G.game.fx_text(gx, gy - 4, body_h + 6.0, "IL NE SENT RIEN !", Color(1.0, 0.85, 0.35))
			return
	else:
		super(att, m)
	if hp <= 0 and is_instance_valid(regent) and regent.modulate.a >= 1.0 and regent.holds():
		regent.next_gauge()
		return
	if hp <= 0 and is_instance_valid(regent) and regent.modulate.a >= 1.0 and regent.saves():
		regent.rewind()
		return
	if riding and queen:
		# la Reine ne tombe de sa moto qu'une fois bien entamée (moins de 55 % de vie)
		heavy = hp <= hp_max * 0.55
		if not heavy:
			state = st
			stun = 0
			vx = vx0
			facing = f0
			move = mv0
			mframe = mf
			return
	if riding:
		if heavy or hp <= 0:
			# désarçonné : il vole, la moto s'écrase
			riding = false
			if state != ST.AIRBORNE and hp > 0:
				vz = 5.0
				vx = att.facing * 2.5
				gz = 0.5
				state = ST.AIRBORNE
			G.shake = maxf(G.shake, 4.0)
			G.game.fx_dust(gx, gy)
			G.game.fx_dust(gx + 16, gy)
		else:
			# la moto encaisse : il continue sur sa lancée
			state = st
			stun = 0
			vx = vx0
			facing = f0
			move = mv0
			hitstop = mini(hitstop, 3)
		return
	if kind == "aurelio2" and hp > 0 and armor >= 2 and state == ST.AIRBORNE and st in [ST.IDLE, ST.WALK, ST.ATTACK]:
		# statue d'or massive : tant que l'or n'est pas fendu, impossible de la soulever
		armor -= 1
		state = ST.HITSTUN
		gz = 0.0
		vz = 0.0
	if hp > 0 and armor > 0 and state == ST.HITSTUN and st in [ST.IDLE, ST.WALK, ST.ATTACK]:
		# Videur : il encaisse sans broncher
		armor -= 1
		state = st
		move = mv0
		mframe = mf
		stun = 0
		vx = 0.0
		facing = f0
	if kind == "knife" and state == ST.AIRBORNE and not has_meta("knife_lost"):
		set_meta("knife_lost", true)
		var k := Projectile.new()
		k.knife_from(gx, gy, -facing)
		G.game.world.add_child(k)


# ------------------------------------------------------------------ tremblement d'impact
func on_hurt() -> void:
	hshake = hitstop + 6


func sync_node() -> void:
	hshake = maxi(0, hshake - 1)
	super()


## Décalage horizontal du tremblement : alterne gauche / droite, s'amortit
func hit_shake_x() -> float:
	if hshake <= 0:
		return 0.0
	var amp := minf(4.0, 1.0 + hshake * 0.35)
	return amp if hshake % 2 == 0 else -amp


# ------------------------------------------------------------------ esquive (Patineuse, Reine à pied, Capitaine Sel)
func try_dodge(p: Fighter) -> bool:
	var q := queen and kind == "queen_foot"
	var cap := kind == "captain"
	var twin := kind == "varron2"
	var don := kind == "aurelio"
	if not (kind == "skater" or kind == "roller" or kind == "croupier" or kind == "tracker" or kind == "regent" or kind == "patron" or kind == "marius" or kind == "extra" or q or cap or twin or don) or spec != "" or dodge_cd > 0 or p.state != ST.ATTACK or p.move == null:
		return false
	if p.mframe > p.move.startup or absf(p.gx - gx) > 95 or absf(p.gy - gy) > G.DEPTH_TOL + 8 or p.gz > 30:
		return false
	var chance := 0.6
	if q:
		chance = 0.45
	elif twin or don or kind in ["regent", "patron", "marius", "extra"]:
		chance = 0.4
	elif kind == "croupier":
		chance = 0.5
	elif kind == "tracker":
		chance = 0.35
	elif cap:
		chance = 0.55 if rage else 0.35     # le vieux loup de mer lit les coups venir, plus encore quand il enrage
	if randf() > chance:
		dodge_cd = 14       # raté : elle ne retente pas sur ce même coup
		return false
	token_release()
	state = ST.DODGE
	timer = 20
	invuln = 16
	dodge_cd = 150 if q or twin or don or kind in ["croupier", "regent", "patron", "marius", "extra"] else 80
	if cap:
		dodge_cd = 80 if rage else 130
		cstat.esquive += 1
	if q:
		qstat.esquive += 1
	vx = -facing * 6.0
	dodge_vy = (-1.0 if gy < p.gy else 1.0) * 1.4
	if gy + dodge_vy * 20 > G.band(gx, gy).y or gy + dodge_vy * 20 < G.band(gx, gy).x:
		dodge_vy = -dodge_vy
	ghosts.clear()
	G.game.fx_dust(gx, gy)
	return true


# ------------------------------------------------------------------ marionnette articulée
# Le sprite fixe est découpé en buste + jambe gauche + jambe droite, chacun animé par des poses.
const HIP := 0.56          # hauteur de la hanche (fraction du sprite depuis le haut)


func _ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Pose locale (personnage tourné vers la droite)
func _pose() -> Dictionary:
	var p := {"rot": 0.0, "off": Vector2.ZERO, "sq": Vector2.ONE, "leg_a": 0.0, "leg_b": 0.0,
		"lift_a": 0.0, "lift_b": 0.0, "smear": 0.0, "tele": false, "whole": false}
	var heavy := kind == "brute"
	match state:
		ST.IDLE:
			var b := sin(anim * 0.07)
			p.sq = Vector2(1.0 - 0.012 * b, 1.0 + 0.018 * b)
			p.rot = 0.02 * sin(anim * 0.035)
		ST.WALK:
			# cycle de marche : jambes en ciseaux, pied avant levé, buste qui rebondit et se balance
			var ph := anim * (0.17 if heavy else 0.22)
			var s := sin(ph)
			var amp := 0.22 if heavy else 0.3
			p.leg_a = s * amp
			p.leg_b = -s * amp
			p.lift_a = maxf(0.0, -cos(ph)) * 2.0
			p.lift_b = maxf(0.0, cos(ph)) * 2.0
			p.off.y = -absf(cos(ph)) * (1.5 if heavy else 2.5)
			p.rot = 0.07 + 0.03 * s       # penché vers l'avant, roulis à chaque pas
			if heavy:
				p.sq = Vector2(1.0 + 0.02 * absf(s), 1.0 - 0.02 * absf(s))
		ST.ATTACK:
			if move != null:
				var su: int = move.startup
				var ac: int = move.active
				if mframe <= su:
					# ÉLAN (télégraphe lisible) : recul, armé, ramassé
					var t := _ease(float(mframe) / su)
					p.tele = true
					if heavy:
						p.rot = -0.38 * t
						p.off = Vector2(-4 * t, -5 * t)
						p.sq = Vector2(1.0 - 0.05 * t, 1.0 + 0.09 * t)
						p.leg_a = 0.1 * t
						p.leg_b = -0.1 * t
					else:
						p.rot = -0.26 * t
						p.off.x = -6 * t
						p.sq = Vector2(1.0 + 0.06 * t, 1.0 - 0.05 * t)
						p.leg_a = 0.08 * t
						p.leg_b = -0.12 * t
					if mframe > su - 6:  # vibration juste avant de frapper
						p.off.x += sin(mframe * 2.5) * 1.0
				elif mframe <= su + ac:
					# FRAPPE : détente brutale, étirement, pas en avant
					var t := float(mframe - su) / ac
					p.smear = 1.0 - t * 0.5
					if heavy:
						p.rot = 0.55
						p.off = Vector2(9, 2)
						p.sq = Vector2(1.12, 0.88)
						p.leg_a = -0.12
						p.leg_b = 0.18
					else:
						p.rot = 0.34
						p.off.x = 12
						p.sq = Vector2(1.08, 0.95)
						p.leg_a = -0.15
						p.leg_b = 0.22
				else:
					# RÉCUPÉRATION : retour amorti
					var t := _ease(float(mframe - su - ac) / move.recovery)
					var k := 1.0 - t
					p.rot = (0.55 if heavy else 0.34) * k
					p.off.x = (9.0 if heavy else 12.0) * k
					p.leg_a = -0.12 * k
					p.leg_b = 0.2 * k
		ST.HITSTUN:
			var k := clampf(stun / 12.0, 0.0, 1.0)
			p.rot = -0.3 * k
			p.off.x = -3 * k
			p.sq = Vector2(1.0 - 0.06 * k, 1.0 + 0.04 * k)
			p.leg_a = -0.2 * k
			p.leg_b = 0.25 * k
		ST.AIRBORNE:
			p.whole = true
			p.rot = -clampf(1.2 - vz * 0.12, 0.4, 1.57)
			p.leg_a = 0.4
			p.leg_b = -0.3
		ST.KNOCKDOWN, ST.DEAD:
			p.whole = true
			p.rot = -1.57
		ST.GETUP:
			p.whole = true
			p.rot = -1.57 * _ease(timer / 22.0)
	return p


func _draw() -> void:
	if _anims.has(kind):
		_draw_frames()
		return
	var m: Dictionary = _meta[kind]
	var tex: Texture2D = _tex[kind]
	var w: float = m.w
	var h: float = m.h
	var ox: float = m.origin[0]
	draw_shadow(1.3 if kind == "brute" else 1.0)
	var p := _pose()
	var shake_x := hit_shake_x()
	# monde : position (sol + hauteur) puis retournement selon le regard
	var base := Transform2D(0.0, Vector2(shake_x, -roundf(gz))) * Transform2D(0.0, Vector2(facing, 1), 0.0, Vector2.ZERO)
	var body: Transform2D = base * Transform2D(0.0, p.off) * Transform2D(p.rot, p.sq, 0.0, Vector2.ZERO)
	var hy := roundf(h * HIP)                    # ligne de hanche dans l'image
	var hip := Vector2(0, -h + hy)
	if p.whole:
		draw_set_transform_matrix(body)
		draw_texture(tex, Vector2(-ox, -h))
	else:
		# jambes d'abord (le buste recouvre la jointure de la hanche)
		var la: Transform2D = body * Transform2D(0.0, hip + Vector2(0, -p.lift_a)) * Transform2D(p.leg_a, Vector2.ZERO) * Transform2D(0.0, -hip)
		draw_set_transform_matrix(la)
		draw_texture_rect_region(tex, Rect2(-ox, -h + hy, ox, h - hy), Rect2(0, hy, ox, h - hy))
		var lb: Transform2D = body * Transform2D(0.0, hip + Vector2(0, -p.lift_b)) * Transform2D(p.leg_b, Vector2.ZERO) * Transform2D(0.0, -hip)
		draw_set_transform_matrix(lb)
		draw_texture_rect_region(tex, Rect2(0, -h + hy, w - ox, h - hy), Rect2(ox, hy, w - ox, h - hy))
		draw_set_transform_matrix(body)
		draw_texture_rect_region(tex, Rect2(-ox, -h, w, hy + 3), Rect2(0, 0, w, hy + 3))
	draw_set_transform(Vector2.ZERO)

	# traînée de l'arme pendant la frappe (croissant plein qui s'estompe)
	if p.smear > 0.0:
		var r: float = move.hb[1]
		var cy: float = -gz - body_h * (0.45 if kind == "brute" else 0.6)
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		var a0 := -1.5 if kind == "brute" else -1.0
		var a1 := 1.1 if kind == "brute" else 0.9
		for i in 13:
			var t := a0 + (a1 - a0) * i / 12.0
			outer.append(Vector2(facing * cos(t) * r * 0.95, cy + sin(t) * r * 0.7))
			inner.append(Vector2(facing * cos(t) * r * 0.62, cy + sin(t) * r * 0.42))
		inner.reverse()
		var poly := outer + inner
		draw_colored_polygon(poly, Color(1, 0.96, 0.88, 0.55 * p.smear))
		draw_polyline(outer, Color(1, 1, 1, 0.95 * p.smear), 2.0)
	# télégraphe : l'ennemi prévient avant de frapper
	if p.tele and (mframe % 6) < 3:
		Txt.draw(self, Txt.body(), Vector2(-20, -gz - body_h - 16), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 18, G.C_DANGER)
	draw_debug_boxes()

## Banc de test des poses : marche 96 images, coup complet, sonné 24 images, en boucle
func _puppet_tick() -> void:
	anim += 1
	var cyc: int = 96 + Moves.get_move(atk_move).startup + Moves.get_move(atk_move).active + Moves.get_move(atk_move).recovery + 24
	var f: int = anim % cyc
	if f < 96:
		state = ST.WALK
		move = null
	elif f < cyc - 24:
		if state != ST.ATTACK:
			move_start(atk_move)
		mframe = f - 96
	else:
		state = ST.HITSTUN
		move = null
		stun = 24 - (f - (cyc - 24))
	sync_node()

# ------------------------------------------------------------------ animations image par image
func _fr(n: String, t: int, loop: bool) -> Array:
	var a: Dictionary = _anims[kind][n]
	var i := int(t * a.fps / 60.0)
	return [n, i % int(a.frames) if loop else mini(i, int(a.frames) - 1)]


func _over(n: String, p: float) -> Array:
	var a: Dictionary = _anims[kind][n]
	return [n, clampi(int(p * a.frames), 0, int(a.frames) - 1)]


func _current_frame() -> Array:
	if fall_on:
		if fall_p < 0.0:
			return ["hurt", int(-fall_p * (int(_anims[kind]["hurt"].frames) - 1))]
		return ["airborne", int(fall_p * (int(_anims[kind]["airborne"].frames) - 1))]
	if spec != "" and not pose.is_empty():
		return pose
	if lurk != "":
		var k_in := "phone" if lurk == "phone" else "lean"
		var k_out := "phone_end" if lurk == "phone" else "unlean"
		if lurk_out > 0:
			var tot := 56.0 if lurk == "phone" else 40.0
			return _over(k_out, 1.0 - lurk_out / tot)
		return _fr(k_in, anim, true)
	if emerge_t > 0 and _anims[kind].has("emerge"):
		return _over("emerge", 1.0 - float(emerge_t) / EMERGE_LEN)
	if summon_t > 0 and kind == "captain":
		return _fr("idle", anim, true)
	if pull_t > 0 and _anims[kind].has("pull"):
		return _over("pull", 1.0 - float(pull_t) / PULL_LEN)
	if charge_t > 0:
		# tronçonneuse brandie : elle l'arme pendant le préavis, puis la tient en avant en fonçant
		var el := CHARGE_LEN - charge_t
		if el < CHARGE_WIND:
			return _over("attack", 0.4 * el / CHARGE_WIND)
		return _over("attack", 0.46 + 0.04 * ((el / 3) % 2))
	if summon_t > 0 and _anims[kind].has("pull"):
		return _over("pull", 0.35 + 0.3 * sin(PI * (1.0 - float(summon_t) / SUMMON_LEN)))
	if riding and skid_t > 0 and _anims[kind].has("stop"):
		# la Reine freine en dérapage, puis fait rugir le moteur
		var sa: Dictionary = _anims[kind]["stop"]
		var si := int(skid_t * sa.fps / 60.0)
		if si < int(sa.frames):
			return ["stop", si]
	if rage_t > 0 and _anims[kind].has("rage"):
		return _over("rage", 1.0 - float(rage_t) / RAGE_LEN)
	if order_t > 0 and _anims[kind].has("order"):
		return _over("order", 1.0 - float(order_t) / ORDER_LEN)
	if block_t > 0 and state in [ST.IDLE, ST.WALK] and _anims[kind].has("block"):
		return _over("block", 1.0 - float(block_t) / BLOCK_LEN)
	match state:
		ST.WALK:
			return _fr("walk", anim, true)
		ST.ATTACK:
			if move != null:
				var an: String = move.anim if _anims[kind].has(move.anim) else "attack"
				var a: Dictionary = _anims[kind][an]
				var n: int = a.frames
				var p0: int = a.phases[0]
				var p1: int = a.phases[1]
				var su: int = move.startup
				var ac: int = move.active
				var i: int
				if mframe <= su:
					i = int(float(mframe) / su * p0)
				elif mframe <= su + ac:
					i = p0 + int(float(mframe - su) / ac * (p1 - p0))
				else:
					i = p1 + int(float(mframe - su - ac) / move.recovery * (n - p1))
				return [an, clampi(i, 0, n - 1)]
		ST.HITSTUN:
			return _fr("broken" if kind == "guard" and guard <= 0 else "hurt", anim_t, false)
		ST.GRABBED:
			# tenu : plié par la prise ; il gigote de plus en plus avant de s'arracher
			var gi: int = grabber.grab_idle if grabber != null and is_instance_valid(grabber) and "grab_idle" in grabber else 0
			# dernières images de la douleur : sans l'étoile d'impact dessinée dans les premières
			var hn: int = _anims[kind]["hurt"].frames
			if gi > 70:
				return ["hurt", hn - 1 - (anim / 4) % 2]
			return ["hurt", hn - 1]
		ST.DODGE:
			if _anims[kind].has("dodge"):
				return _over("dodge", 1.0 - timer / 20.0)
			return _fr("walk", anim * 2, true)
		ST.AIRBORNE:
			return _fr("airborne", anim_t, false)
		ST.DEAD:
			return _fr("dead" if _anims[kind].has("dead") else "knockdown", anim_t, false)
		ST.KNOCKDOWN:
			return _fr("knockdown", anim_t, false)
		ST.GETUP:
			return _over("getup", 1.0 - timer / 22.0)
	return _fr("idle", anim, true)


func _draw_frames() -> void:
	if state != _prev_state:
		anim_t = 0
		_prev_state = state
	else:
		anim_t += 1
	draw_shadow((1.3 if kind == "brute" else 1.0) * vis_scale)
	if pull_t > 0:
		_draw_chain()
	var fr := _current_frame()
	var a: Dictionary = _anims[kind][fr[0]]
	var shake_x := hit_shake_x()
	# images rémanentes de l'esquive (teinte statique, de plus en plus transparentes)
	for i in ghosts.size():
		var gp: Vector2 = ghosts[i] - Vector2(gx, gy)
		draw_set_transform(gp + Vector2(0, -roundf(gz)), 0.0, Vector2(facing * vis_scale, vis_scale))
		draw_frame(a, fr[1], a.w, a.h, Color(G.C_STATIQUE, 0.4 - i * 0.07))
	draw_set_transform(Vector2(shake_x, -roundf(gz)), 0.0, Vector2(facing * vis_scale, vis_scale))
	if power_t > 0:
		# contour d'or qui palpite, plus nerveux quand l'Éclat va s'éteindre
		var pk := 0.5 + 0.5 * sin(power_t * (0.18 if power_t > 150 else 0.5))
		for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
			draw_set_transform(Vector2(shake_x, -roundf(gz)) + o, 0.0, Vector2(facing * vis_scale, vis_scale))
			draw_frame(a, fr[1], a.w, a.h, Color(3.0, 2.2, 0.7, 0.35 + 0.4 * pk))
		draw_set_transform(Vector2(shake_x, -roundf(gz)), 0.0, Vector2(facing * vis_scale, vis_scale))
	draw_frame(a, fr[1], a.w, a.h)
	draw_set_transform(Vector2.ZERO)
	if spec == "testudo" and spec_t > 14:
		# garde piégée : un éclat bleu court sur le bouclier, il ne faut pas taper de face
		var gc := Vector2(facing * 30.0 * vis_scale, -52.0 * vis_scale)
		var gk := 0.5 + 0.5 * sin(spec_t * 0.3)
		draw_arc(gc, (24.0 + 3.0 * gk) * vis_scale, 0, TAU, 28, Color(0.45, 0.85, 1.0, 0.5 + 0.4 * gk), 2.5)
		draw_arc(gc, (30.0 + 5.0 * gk) * vis_scale, 0, TAU, 28, Color(0.45, 0.85, 1.0, 0.25 * gk), 1.5)
	if kind == "raptor":
		_draw_sight()
	elif kind == "astro" and state == ST.ATTACK and move != null and move.name == "e_moon" and mframe <= move.startup:
		var c := lock_at - Vector2(gx, gy)
		var k: float = float(mframe) / move.startup
		var pts := PackedVector2Array()
		for i in 25:
			pts.append(c + Vector2(cos(TAU * i / 24.0) * lerpf(64.0, 46.0, k), sin(TAU * i / 24.0) * lerpf(22.0, 15.0, k)))
		draw_polyline(pts, Color(1.0, 0.3, 0.2, 0.4 + 0.6 * k), 2.0)
	elif kind == "samurai" and state == ST.ATTACK and move != null and move.name == "e_iai" and mframe > move.startup - 16 and mframe <= move.startup:
		# l'éclat sur la lame : le trait part
		var g: float = 1.0 - absf(mframe - (move.startup - 8)) / 8.0
		var c := Vector2(-facing * 26.0, -40.0) * vis_scale
		draw_line(c - Vector2(16.0 * g, 0), c + Vector2(16.0 * g, 0), Color(1, 1, 1, g), 2.0)
		draw_line(c - Vector2(0, 16.0 * g), c + Vector2(0, 16.0 * g), Color(1, 1, 1, g), 2.0)
	if state == ST.ATTACK and move != null and mframe <= move.startup and (mframe % 6) < 3:
		Txt.draw(self, Txt.body(), Vector2(-20, -gz - body_h - 16), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 18, G.C_DANGER)
	draw_debug_boxes()


## Rapace : le point visé par son rayon, ou l'ombre des serres qui se resserre avant la plongée
func _draw_sight() -> void:
	var c := Vector2.ZERO
	var k := 0.0
	if state == ST.ATTACK and move != null and move.name == "e_laser" and mframe <= move.startup:
		c = lock_at - Vector2(gx, gy)
		k = float(mframe) / move.startup
		draw_line(Vector2(facing * 16.0, -gz - 18.0), c, Color(1.0, 0.3, 0.2, 0.2 + 0.4 * k), 1.0)
	elif spec == "serres" and talon_at == 0 and spec_t <= 48:
		k = spec_t / 48.0
	else:
		return
	var r := lerpf(34.0, 20.0, k)
	for i in 4:
		var a := i * TAU / 4.0 + spec_t * 0.05 + mframe * 0.05
		var pts := PackedVector2Array()
		for j in 7:
			pts.append(c + Vector2(cos(a + j * 0.17) * r, sin(a + j * 0.17) * r * 0.4))
		draw_polyline(pts, Color(1.0, 0.3, 0.2, 0.5 + 0.5 * k), 2.0)


## Reine : la chaîne qui pend du plafond jusqu'à son poing levé (elle la tire d'un coup sec)
static var _chain_tex: Texture2D = null


## Chaîne d'acier (image Higgsfield HD) qui pend du plafond jusqu'à sa main ; elle se tend quand elle tire
func _draw_chain() -> void:
	if _chain_tex == null:
		_chain_tex = G.load_texture("res://assets/props/chain_hd.png")
	var k := 1.0 - float(pull_t) / PULL_LEN
	var yank := clampf((k - 0.35) * 5.0, 0.0, 1.0) * (1.0 - clampf((k - 0.75) * 4.0, 0.0, 1.0))
	var hand := Vector2(facing * 13.0, -roundf(gz) - 92.0 + yank * 14.0)
	var top_y := -360.0
	var cw := 8.0                                   # largeur à l'écran (unités de jeu)
	var px := cw / _chain_tex.get_width()           # unités par pixel de l'image
	var seg := _chain_tex.get_height() * px         # longueur d'une image de chaîne
	var x := hand.x + sin(k * 12.0) * 0.6 * (1.0 - yank) - cw * 0.5
	var y := top_y
	while y < hand.y:
		var l := minf(seg, hand.y - y)
		draw_texture_rect_region(_chain_tex, Rect2(x, y, cw, l), Rect2(0, 0, _chain_tex.get_width(), l / px))
		y += seg
