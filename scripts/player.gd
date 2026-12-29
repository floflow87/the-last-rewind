class_name Player
extends Fighter
## NYSSA DES SABLES : entrées + machine à états + animations issues des vidéos Higgsfield

var base := "res://assets/characters/nyssa/"
var pidx := 0                # numéro du joueur (0 = J1)
var dev := G.DEV_ANY         # périphérique qui le pilote
var bot := false             # piloté par l'ordinateur (banc --coop)
var hero_id := "nyssa"
var cine := ""               # scène scriptée : "walk" (va se placer), "enter" (se retourne et entre de dos)
var cine_t := 0
var cine_to := Vector2.ZERO
var lives := 3
var lives_lost := 0
var ate := false              # a mangé dans cette Strate (défi « sans rien manger »)
var spd_mul := 1.0

var anims := {}            # nom -> {tex, frames, w, h, origin, fps, loop}
var air_count := 0
var dodge_cd := 0
const TAUNT_CD := 720        # 12 s entre deux nargues qui rendent de l'énergie (la nargue reste toujours possible)
var taunt_cd := 0
var check_with = null        # coop : le partenaire avec qui il se fait un check (L1 près de lui)
const CHECK_LEN := 48
## pose du check : planche, image bras replié, image bras tendu vers le partenaire
const CHECK_REACH := {"wu": 40.0, "gravel": 34.0, "nyssa": 30.0, "flic": 34.0, "meca": 30.0, "barbare": 40.0, "marius": 34.0, "muet": 38.0}   # demi-écart au contact
const FEMALE_HEROES := ["nyssa", "meca", "barbare"]
const CHECK_POSE := {"wu": ["atk1", 0, 7], "gravel": ["call", 18, 29], "nyssa": ["taunt", 0, 8], "meca": ["atk1", 0, 5], "barbare": ["taunt", 0, 10], "marius": ["atk3", 0, 4], "muet": ["atk1", 0, 6]}
var dodge_vy := 0.0
var anim_name := "idle"
var anim_t := 0            # images depuis le début de l'animation courante
var dive_landed := false
var land_seq: Array = []      # fin d'un coup aérien, jouée au sol si on touche terre avant de l'avoir terminé
var air_jump_ok := true      # un double saut par envol, débloqué en touchant un ennemi en l'air
var hit_confirm := false
var pick_target = null       # objet en train d'être ramassé
var grab_whiff := false      # R2 sans personne à portée : il fait quand même le geste d'attraper
# COUP CHARGÉ : attaque maintenue CHARGE_FULL images, puis relâchée -> sort du héros
const CHARGE_FULL := 42      # ≈ 0,7 s
const CHARGE_COL := {"nyssa": Color(0.95, 0.78, 0.45), "gravel": Color(1.0, 0.55, 0.18), "wu": Color(1.0, 0.85, 0.35), "flic": Color(0.4, 0.78, 1.0), "meca": Color(1.0, 0.45, 0.7), "barbare": Color(1.0, 0.42, 0.2), "marius": Color(0.3, 0.95, 0.85), "muet": Color(0.95, 0.95, 0.95)}
var charge_t := 0
var _skills := {}            # compétences achetées chez Marius (lues une fois)


func _skill(s: String) -> bool:
	if not _skills.has(s):
		_skills[s] = G.has_skill(hero_id, s)
	return _skills[s]
# ARME : barre de fer ramassée au sol, BAR_USES coups puis elle casse ; lâchée si on est renversé
const BAR_USES := 8
var weapon := ""
var weapon_uses := 0
static var _bar_tex: Texture2D
# SAISIE (à la Streets of Rage) : marcher contre un ennemi debout l'attrape
var held: Fighter = null      # ennemi tenu
var grab_push := 0            # images passées à pousser contre un ennemi
var grab_hits := 0            # coups de genou portés
var grab_act := ""            # "" (tenir) / "knee" / "throw_f" / "throw_b"
var grab_away := 0            # images passées à s'éloigner (lâcher prise)
var grab_from := 0.0          # x de l'ennemi au moment où on l'attrape (il est tiré contre le joueur)
var grab_idle := 0            # images tenues sans rien faire : l'ennemi se libère à GRAB_FREE
const GRAB_FREE := 125        # ≈ 2 s
# animations propres à un héros, remplacées par une animation proche tant que ses planches n'existent pas
const STAND_IN := {"atk4": "atk2", "scoop": "launcher", "spike": "air_attack", "bar_swing": "atk2", "bar_swing2": "atk3"}
# image « main tendue » au moment d'empoigner (sans traînée de lame ni tir)
const GRAB_REACH := {"nyssa": ["atk1", 6], "gravel": ["atk2", 6], "wu": ["atk1", 4], "meca": ["atk1", 6], "barbare": ["shoot", 16], "marius": ["atk3", 5], "muet": ["atk1", 6]}
const GRAB_DIST := 27.0

# entrées
var in_x := 0
var in_y := 0
var buf := {"attack": 0, "jump": 0, "super": 0, "taunt": 0, "dodge": 0, "pick": 0, "grab": 0, "ultra": 0, "rewind": 0}
var prev_held := {}
var tap_dir := 0
var tap_timer := 0
var prev_in_x := 0
var demo_frame := 0


func _ready() -> void:
	add_to_group("players")
	team = 0
	if pidx < G.slots.size():
		var sl: Dictionary = G.slots[pidx]
		dev = sl.dev
		bot = sl.bot
		hero_id = sl.hero
	else:
		hero_id = G.hero
	var hd := G.hero_data(hero_id)
	hp = hd.hp
	hp_max = hd.hp
	spd_mul = hd.speed
	vis_scale = G.PLAYER_SCALE * hd.scale
	body_w = float(hd.body[0]) * vis_scale
	body_h = float(hd.body[1]) * vis_scale
	meter = 0                  # la jauge se remplit en combattant
	# améliorations achetées chez Marius (pas au dojo ni en démo)
	if not G.demo and not ("--training" in OS.get_cmdline_user_args()) and G.mode != "training":
		var u := G.upgrade(hero_id)
		lives = 3 + int(G.dif("lives")) + int(G.RANKS[u.rang - 1][1] if u.rang > 0 else 0)
		if pidx == 0:
			G.lives = lives
		if u.jauge:
			meter = G.METER_MAX
		if u.barre:
			weapon = "bar"
			weapon_uses = BAR_USES
	# planches du héros ; tant que les siennes n'existent pas (vidéos pas encore tournées), on prend celles de Nyssa
	base = G.hero_dir(hero_id)
	var jp := base + hero_id + ".json"
	if not FileAccess.file_exists(jp):
		push_warning("Planches de %s absentes : doublure avec celles de Nyssa" % hero_id)
		base = "res://assets/characters/nyssa/"
		jp = base + "nyssa.json"
	var man: Dictionary = G.load_json(jp)
	for n in man.anims:
		var a: Dictionary = man.anims[n]
		a["tex"] = G.load_texture(base + a.file)
		anims[n] = a
	# manteau bleu nuit et peau sombre : l'étalonnage des niveaux les noircissait
	if base.ends_with("/flic_t2/") and material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter("lift", 0.45)


# ------------------------------------------------------------------ entrées
func _held() -> Dictionary:
	if G.demo or bot:
		return _vitrine(_demo_held())
	if G.game != null and G.game.combo_script.size() > 0 and pidx == 0:
		# banc de test : touches scriptées (a = attaque, j = saut, d = bas), tenues 3 images
		var h0 := {"left": false, "right": false, "up": false, "down": false, "attack": false,
			"jump": false, "super": false, "taunt": false, "dodge": false, "run": false, "grab": false, "rewind": false}
		for f0 in G.game.combo_script:
			if G.game.frame >= f0 and G.game.frame < f0 + 3:
				var k: String = G.game.combo_script[f0]
				h0.attack = "a" in k
				h0.jump = "j" in k
				h0.down = "d" in k
				h0.right = "r" in k
				h0.left = "l" in k
				h0.up = "u" in k
				h0.dodge = "o" in k
				h0.super = "s" in k
				h0.taunt = "t" in k
				h0.grab = "g" in k
				h0.pick = "p" in k
				h0.rewind = "w" in k
		return h0
	var h := {"left": false, "right": false, "up": false, "down": false, "attack": false,
		"jump": false, "super": false, "taunt": false, "dodge": false, "pick": false, "run": false, "grab": false, "rewind": false}
	var pid := dev if dev >= 0 else (G.pad() if dev == G.DEV_ANY else -1)
	if pidx == 0 and not bot and dev != G.DEV_ANY:
		# J1 n'est jamais privé d'une commande : il garde le clavier et la première manette libre
		# (titre validé au clavier puis manette branchée, ou l'inverse)
		if dev == G.DEV_KEYS:
			pid = G.free_pad(0)
		if dev == G.DEV_KEYS or G.dev_free_for(G.DEV_KEYS, 0):
			# son clavier (le sien, ou personne d'autre ne l'a pris)
			for a in ["left", "right", "up", "down", "super", "taunt", "dodge", "pick", "jump", "rewind"]:
				h[a] = G.key_held(a)
			h.attack = G.key_held("atk")
			h.ultra = h.super and h.dodge
		return _pad_held(h, pid)
	if dev != G.DEV_ANY and dev != G.DEV_KEYS:
		return _pad_held(h, pid)
	# touches personnalisables (pause > liste des coups > clavier)
	for a in ["left", "right", "up", "down", "super", "taunt", "dodge", "pick", "jump", "rewind"]:
		h[a] = G.key_held(a)
	h.attack = G.key_held("atk")
	h.ultra = h.super and h.dodge          # clavier : super + roulade ensemble (L + I)
	h.run = false
	return _pad_held(h, pid if dev == G.DEV_ANY else -1)


func _pad_held(h: Dictionary, pid: int) -> Dictionary:
	if pid >= 0:
		# manette (DualSense : □ attaque, ✕ saut, △ super, ○ roulade, L1 provocation, R1 ramasser, L2 courir, R2 saisir)
		var ax := Input.get_joy_axis(pid, JOY_AXIS_LEFT_X)
		var ay := Input.get_joy_axis(pid, JOY_AXIS_LEFT_Y)
		h.left = h.left or ax < -0.35 or Input.is_joy_button_pressed(pid, JOY_BUTTON_DPAD_LEFT)
		h.right = h.right or ax > 0.35 or Input.is_joy_button_pressed(pid, JOY_BUTTON_DPAD_RIGHT)
		h.up = h.up or ay < -0.35 or Input.is_joy_button_pressed(pid, JOY_BUTTON_DPAD_UP)
		h.down = h.down or ay > 0.35 or Input.is_joy_button_pressed(pid, JOY_BUTTON_DPAD_DOWN)
		h.attack = h.attack or G.pad_held(pid, "atk")
		h.jump = h.jump or G.pad_held(pid, "jump")
		h.super = h.super or G.pad_held(pid, "super")
		h.taunt = h.taunt or G.pad_held(pid, "taunt")
		h.dodge = h.dodge or G.pad_held(pid, "dodge")
		h.pick = h.pick or G.pad_held(pid, "pick")
		h.rewind = h.rewind or G.pad_held(pid, "rewind")
		h.run = Input.get_joy_axis(pid, JOY_AXIS_TRIGGER_LEFT) > 0.5      # L2 : courir
		h.grab = Input.get_joy_axis(pid, JOY_AXIS_TRIGGER_RIGHT) > 0.5    # R2 : saisir l'ennemi à portée
		h.ultra = h.get("ultra", false) or (h.run and h.grab)              # L2 + R2 : ULTRA (3 jauges pleines)
	return h


## Banc --ultra=N : le joueur N lance son ULTRA après quatre secondes ; les autres partent avec leurs jauges pleines
func _vitrine(h: Dictionary) -> Dictionary:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--ultra="):
			continue
		var mine: bool = pidx == int(a.trim_prefix("--ultra="))
		if demo_frame == 1 and not mine:
			meter = G.METER_MAX
		if mine and demo_frame > 240 and not has_meta("vitrine"):
			if G.game.ultra_t > 0:
				set_meta("vitrine", true)
				continue
			meter = G.METER_MAX
			for k in h:
				h[k] = false
			h.ultra = demo_frame % 4 < 2
	return h


var demo_x := 0.0
var demo_still := 0
var demo_detour := 0
var demo_side := 1


## Mode démo : petit robot qui avance, s'aligne sur l'ennemi le plus proche et enchaîne les coups
func _demo_held() -> Dictionary:
	demo_frame += 1
	var h := {"left": false, "right": false, "up": false, "down": false, "attack": false,
		"jump": false, "super": false, "taunt": false, "dodge": false, "run": false, "grab": false}
	var best: Fighter = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.state != ST.DEAD and (best == null or absf(e.gx - gx) < absf(best.gx - gx)):
			best = e
	var f := demo_frame + pidx * 37      # les robots ne frappent pas en même temps
	# bloqué contre une épave ou un objet : il en fait le tour, par le haut puis par le bas
	demo_still = demo_still + 1 if absf(gx - demo_x) < 0.3 and state == ST.WALK and (best == null or absf(best.gx - gx) > 56 or absf(best.gy - gy) > 12) else 0
	demo_x = gx
	if demo_still > 20 and demo_detour <= 0:
		demo_detour = 90
		demo_side = -demo_side
	demo_detour -= 1
	if best == null:
		h.right = true
		# allée verticale : une fois entre ses murs, on la remonte jusqu'à la rue du haut
		for r in G.floors:
			var ox := G.floor_dx(r, gy)
			if r.get("cam", "") == "follow" and gx >= float(r.x0) + ox + 20.0 and gx <= float(r.x1) + ox + 3.0 and gy > float(r.top) + 60.0:
				h.right = gx < (float(r.x0) + float(r.x1)) * 0.5 + ox
				h.up = true
		if demo_detour > 0 and not h.up:
			h.up = demo_side < 0
			h.down = demo_side > 0
		if G.game.ride != null:
			G.game.ride.bot_help(self, h, null)
		if G.game.kairos != null:
			G.game.kairos.bot_help(self, h)
			Regent.bot_help(self, h)
		return h
	var dx := best.gx - gx
	var dy := best.gy - gy
	if absf(dx) > 44:
		h.right = dx > 0
		h.left = dx < 0
	if absf(dy) > 5:
		h.down = dy > 0
		h.up = dy < 0
	if absf(dx) <= 56 and absf(dy) <= 10:
		var beat := 90 if G.demo_mul <= 1.0 else 54
		var cyc := (f / beat) % 6
		var o := f % beat
		h.right = dx > 0 and o < 2
		h.left = dx < 0 and o < 2
		match cyc:
			0, 3:
				h.attack = o in [2, 12, 22, 32]
			1:
				h.attack = o in [2, 12, 34, 46]
				h.jump = o == 22
			2:
				h.super = o == 2
			4:
				h.attack = o in [2, 20, 32] or o == 3
				h.jump = o == 3
			5:
				h.jump = o == 2
				h.super = o == 20
	if G.demo_mul > 1.0:            # banc --costaud : il court vers les ennemis et garde ses ULTRA pour les groupes
		if absf(dx) > 130.0:
			h.run = true
		var near := get_tree().get_nodes_in_group("enemies").filter(func(e): return e.hp > 0 and absf(e.gx - gx) < 330.0)
		if meter >= G.METER_MAX and (near.size() >= 4 or near.any(func(e): return e.is_boss) or not near.is_empty() and f % 900 < 200) and gz <= 0.0 and G.game.ultra_t <= 0:
			h["ultra"] = f % 4 < 2
			h.attack = false
		for e in get_tree().get_nodes_in_group("enemies"):      # moto lancée : il l'attend de face et la cueille au coup spécial
			var d: float = (gx - e.gx) * e.facing
			if e.kind == "rider" and e.riding and e.ride_phase == 1 and d > 0.0 and d < 170.0 and absf(e.gy - gy) < 30.0:
				for k in ["left", "right", "up", "down", "run", "attack", "jump", "super"]:
					h[k] = false
				h.right = e.gx > gx and facing < 0
				h.left = e.gx < gx and facing > 0
				h.super = d < 84.0 and d > 60.0
	if "--parade" in OS.get_cmdline_user_args():       # banc : il roule vers l'attaquant juste avant le coup
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.state == ST.ATTACK and e.move != null and e.mframe in range(e.move.startup - 3, e.move.startup) and absf(e.gx - gx) < 90.0 and absf(e.gy - gy) < 14.0:
				h.attack = false
				h.jump = false
				h.super = false
				h.right = e.gx > gx
				h.left = e.gx <= gx
				h.dodge = demo_frame % 2 == 0
				break
	if "--rembo" in OS.get_cmdline_user_args() and hp < hp_max - 20 and demo_frame % 30 == 0:       # banc : il rembobine dès qu'il peut
		meter = G.METER_BAR * G.REWIND_BARS
		h["rewind"] = true
	if G.game.lift != null:
		G.game.lift.bot_help(self, h, best)
	if G.game.kairos != null:
		G.game.kairos.bot_help(self, h)
		Regent.bot_help(self, h)
	if G.game.ride != null:
		G.game.ride.bot_help(self, h, best)
	if G.game.trains != null and G.game.trains.danger(gx, gy):
		# une rame arrive : on quitte la voie, toutes affaires cessantes
		var sy: float = G.game.trains.safe_y(gx, gy)
		h.down = sy > gy
		h.up = sy < gy
		h.attack = false
		h.super = false
	return h


func input_update(freeze: bool) -> void:
	var h := _held()
	if Entree.on() or G.game != null and G.game.kairos is Coeur and G.game.kairos.talking():      # il écoute ou regarde : aucune commande, donc aucune marche
		if h.attack and not prev_held.get("attack", false) and not G.demo and not bot:
			if Entree.on():
				Entree.cur.skip = true
			else:
				G.game.kairos.seuil_next = true
		var att: bool = h.attack
		for k in h:
			h[k] = false
		prev_held = {"attack": att}
		for k in buf:
			buf[k] = 0
		in_x = 0
		in_y = 0
		prev_in_x = 0
		running = false
		return
	in_x = (1 if h.right else 0) - (1 if h.left else 0)
	in_y = (1 if h.down else 0) - (1 if h.up else 0)
	if G.flip < 0.0 and not bot and not G.demo:
		in_y = -in_y           # écran renversé : le stick suit ce que l'on voit
	var dec := 0 if freeze else 1
	for k in buf:
		var pressed: bool = h.get(k, false) and not prev_held.get(k, false)
		buf[k] = G.BUFFER_FRAMES if pressed else maxi(0, buf[k] - dec)
	prev_held = h
	# course : double appui sur une direction (ou gâchette droite)
	if in_x != 0 and prev_in_x == 0:
		if tap_timer > 0 and tap_dir == in_x:
			running = true
		tap_dir = in_x
		tap_timer = 14
	tap_timer = maxi(0, tap_timer - 1)
	if h.run and in_x != 0:
		running = true
	if in_x == 0:
		running = false
	prev_in_x = in_x


## ULTRA : L2 + R2 (clavier L + I), les 3 jauges pleines, la compétence achetée au bout de l'arbre
func _try_ultra() -> bool:
	if buf.ultra <= 0:
		return false
	var free := state in [ST.IDLE, ST.WALK] or (state == ST.PICKUP and grab_whiff)
	if not free or gz > 0.5 or meter < G.METER_MAX or not G.ULTRA_READY or not G.has_skill(hero_id, "ultra") or not G.game.can_ultra():
		return false
	buf.ultra = 0
	buf.super = 0
	buf.dodge = 0
	buf.grab = 0
	meter = 0
	state = ST.IDLE
	grab_whiff = false
	vx = 0.0
	running = false
	G.game.start_ultra(self)
	return true


func buf_age(k: String) -> int:
	return G.BUFFER_FRAMES - buf[k]


# ------------------------------------------------------------------ actions
## PARADE : rouler VERS l'ennemi à l'instant où il frappe. Le coup rebondit, il est sonné, et l'énergie remonte.
var parries := 0
var parry_x := 0.0           # départ de la roulade
var parry_d := 0             # sens de la roulade si elle est dirigée par le joueur (0 : roulade de recul)

func parry_open(att: Fighter) -> bool:
	return state == ST.DODGE and parry_d != 0 and 22 - timer <= int(G.dif("parry")) and signf(att.gx - parry_x) == float(parry_d)


func parry(att: Fighter) -> void:
	parries += 1
	state = ST.IDLE
	timer = 0
	vx = 0.0
	dodge_vy = 0.0
	dodge_cd = 0
	parry_d = 0
	facing = 1 if att.gx > parry_x else -1
	if (att.gx - gx) * facing < 26.0:
		gx = att.gx - facing * 34.0      # la roulade l'avait emporté trop loin : il reste devant lui
	invuln = 26
	meter = mini(G.METER_MAX, meter + G.METER_BAR / 2)
	hitstop = 9
	var boss: bool = att.get("is_boss") == true
	if boss:
		att.hitstop = 26                 # un boss encaisse le contretemps, son attaque continue
	else:
		att.token_release()
		att.move = null
		att.state = ST.HITSTUN
		att.stun = 55
		att.vx = facing * 1.6
		att.hitstop = 9
	G.super_flash = maxi(G.super_flash, 5)
	G.shake = maxf(G.shake, 3.0)
	G.game.fx_spark(gx + facing * 22.0, gy + 1, 46.0, true)
	G.game.fx_text(gx, gy, 92, "PARADE !", G.C_ECLAT, false, 26)
	Audio.cue("clash", 1.0, 0.03)
	G.rumble(self, 0.3, 0.9, 0.16)
	if "--parade" in OS.get_cmdline_user_args():
		print("[parade] n=%d contre %s f=%d" % [parries, att.get("kind"), G.game.frame])


func start_dodge() -> void:
	buf.dodge = 0
	var d := in_x if in_x != 0 else -facing
	parry_x = gx
	parry_d = in_x
	state = ST.DODGE
	timer = 22
	invuln = 20
	dodge_cd = 30
	vx = d * 6.6           # ≈ 70 px parcourus (au lieu de 40)
	dodge_vy = in_y * 2.2
	release_grab()
	move = null


func try_ground_actions() -> bool:
	if buf.super > 0 and meter >= G.METER_BAR:
		buf.super = 0
		if in_x != 0: facing = in_x
		move_start("super_spin")
		return true
	if buf.attack > 0 and buf.jump > 0:          # lanceur : attaque + saut
		buf.attack = 0
		buf.jump = 0
		air_count = 0
		if in_x != 0: facing = in_x
		move_start("rising")
		return true
	if buf.pick > 0:
		# Entrée : se baisser pour ramasser l'objet sous ses pieds
		buf.pick = 0
		var pk = _near_pickup()
		state = ST.PICKUP
		vx = 0.0
		grab_whiff = false
		pick_target = pk
		timer = 24 if pk != null else 16      # rien sous ses pieds : il se baisse quand même, plus vite
		return true
	if buf.attack > 0 and buf_age("attack") >= 2:  # 2 images pour laisser le temps du lanceur
		buf.attack = 0
		if in_x != 0: facing = in_x
		if weapon == "bar" and not (in_y > 0 and in_x == 0):
			move_start("bar_swing")      # arme en main : coups de barre (allonge plus longue)
			return true
		if in_y > 0 and in_x == 0:
			move_start("scoop")          # ↓+J : Faucheuse (relève un ennemi à terre)
			return true
		if running:
			running = false
			move_start("dash_slide")
		else:
			move_start("jab1")
		return true
	if buf.jump > 0 and buf_age("jump") >= 2:
		buf.jump = 0
		state = ST.JUMP
		vz = 7.6
		gz = 0.5
		vx = in_x * (3.4 if running else 2.1) * spd_mul
		air_count = 0
		return true
	if buf.taunt > 0:
		buf.taunt = 0
		var mate = _check_partner()
		if mate != null:
			_start_check(mate)
			mate._start_check(self)
			return true
		check_with = null
		state = ST.TAUNT
		timer = 0
		vx = 0.0
		return true
	if buf.dodge > 0 and dodge_cd == 0:
		start_dodge()
		return true
	return false


# ------------------------------------------------------------------ saisie
func _grab_target() -> Fighter:
	if running or in_x != facing or gz > 0.5:
		return null
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.is_boss or e.kind == "lion" or e.entering or e.puppet or e.riding:
			continue
		if not e.state in [ST.IDLE, ST.WALK, ST.HITSTUN] or e.gz > 1.0:
			continue
		var dx: float = (e.gx - gx) * facing
		if dx > 4.0 and dx < GRAB_DIST + 18.0 and absf(e.gy - gy) < 9.0:
			return e
	return null


## Ennemi à portée de R2 : devant OU derrière (il se retourne), un peu plus loin qu'en marchant contre lui
## Distance de tenue : Gravel est plus large, l'ennemi tenu ne doit pas rentrer dans son corps
func _gdist() -> float:
	return GRAB_DIST + (10.0 if hero_id == "gravel" else 0.0)


func _grab_target_near() -> Fighter:
	if gz > 0.5:
		return null
	var best: Fighter = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or e.is_boss or e.kind == "lion" or e.entering or e.puppet or e.riding:
			continue
		if not e.state in [ST.IDLE, ST.WALK, ST.HITSTUN] or e.gz > 2.0:
			continue
		if absf(e.gx - gx) < GRAB_DIST + 34.0 and absf(e.gy - gy) < 14.0:
			if best == null or absf(e.gx - gx) < absf(best.gx - gx):
				best = e
	return best


func _start_grab_near() -> bool:
	var e := _grab_target_near()
	if e == null:
		return false
	buf.grab = 0
	facing = 1 if e.gx >= gx else -1
	_begin_grab(e)
	return true


func _try_grab() -> void:
	var e := _grab_target()
	grab_push = grab_push + 1 if e != null else 0
	if e == null or grab_push < 7:      # un court instant contre lui : pas de saisie par accident
		return
	grab_push = 0
	_begin_grab(e)


## Empoignade à la Streets of Rage : il tend le bras, tire l'ennemi par le col contre lui (choc, secousse),
## puis le tient ; l'ennemi se débat et se libère au bout de ~2 s si le joueur ne fait rien
func _begin_grab(e: Fighter) -> void:
	held = e
	state = ST.GRAB
	timer = 0
	grab_hits = 0
	grab_act = "snatch"
	grab_away = 0
	grab_from = e.gx
	vx = 0.0
	running = false
	e.grabbed_by(self)
	e.hit_flash = 6
	G.shake = maxf(G.shake, 2.5)
	G.game.fx_spark(lerpf(gx, e.gx, 0.6), gy + 1, body_h * 0.62, false)
	G.game.fx_text(gx + facing * 12, gy, 70, "SAISIE", Color.WHITE)


## Le joueur n'a rien fait : l'ennemi s'arrache, le repousse et reprend ses distances
func _grab_break_free() -> void:
	var e = held
	release_grab()
	if e != null and is_instance_valid(e):
		e.vx = facing * 2.6
		e.stun = 14
		G.game.fx_dust(e.gx, e.gy)
		G.game.fx_text(e.gx, e.gy, 80, "LIBÉRÉ !", G.C_DANGER)
	gx -= facing * 6.0
	G.game.fx_dust(gx, gy)
	G.shake = maxf(G.shake, 2.0)
	state = ST.IDLE


# ------------------------------------------------------------------ enjamber la barrière du quai et sauter sur le toit de la rame
const VAULT_UP := 14         # il prend appui et monte
const VAULT_TOP := 24        # accroupi sur la barrière
const VAULT_FLY := 40        # le grand saut
const VAULT_H := 38.0
var vault_t := 0
var vault_y := Vector2.ZERO  # le toit est plus bas que le quai
var vault_a := Vector3.ZERO  # départ, x de la barrière, x d'arrivée


func vault(rail: float, land: float, down := 0.0) -> void:
	vault_y = Vector2(gy, gy + down)
	release_grab()
	move = null
	running = false
	vx = 0.0
	vz = 0.0
	facing = 1
	state = ST.JUMP
	anim_t = 0
	vault_t = 1
	vault_a = Vector3(gx, rail, land)
	Audio.cue("slide", -8.0)


func _vault_tick() -> void:
	invuln = maxi(invuln, 2)
	for k in buf:
		buf[k] = 0
	if vault_t <= VAULT_UP:
		var k := float(vault_t) / VAULT_UP
		gx = lerpf(vault_a.x, vault_a.y, smoothstep(0.0, 1.0, k))
		gz = VAULT_H * sin(k * PI * 0.5)
		if vault_t == VAULT_UP:
			Audio.cue("metal_hit", -8.0)
	elif vault_t <= VAULT_TOP:
		gx = vault_a.y
		gz = VAULT_H
	else:
		var n := float(vault_t - VAULT_TOP)
		var k := n / VAULT_FLY
		gx = lerpf(vault_a.y, vault_a.z, k)
		gy = lerpf(vault_y.x, vault_y.y, k)
		gz = VAULT_H * (1.0 - k) + 4.0 * 62.0 * k * (1.0 - k)
	vault_t += 1
	anim_t += 1
	if vault_t == VAULT_TOP + 1:
		anim_t = 0
		Audio.cue("slide", -4.0)
	if vault_t > VAULT_TOP + VAULT_FLY:
		vault_t = 0
		gz = 0.0
		state = ST.LAND
		timer = 8
		anim_t = 0
		invuln = 20
		G.shake = maxf(G.shake, 4.0)
		Audio.cue("metal", -2.0)
		G.game.fx_dust(gx, gy)


# ------------------------------------------------------------------ saisi par un ennemi (Gros-Maillon, le Métro)
var seizer: Enemy = null         # celui qui le tient à bout de bras
var struggle := 0                # touches martelées pour se libérer
const STRUGGLE_MAX := 7
var toss_vy := 0.0               # jeté vers la voie : dérive en profondeur pendant le vol
var toss_n := 0


func seized_by(e: Enemy) -> void:
	release_grab()
	seizer = e
	struggle = 0
	move = null
	vx = 0.0
	vz = 0.0
	state = ST.GRABBED
	anim_t = 0
	G.game.fx_text(clampf(gx, G.game.cam_x + 240.0, G.game.cam_x + G.GAME_W - 180.0), gy, 150, "MARTÈLE LES TOUCHES !", G.C_DANGER, true)


func _seized_tick() -> void:
	invuln = maxi(invuln, 2)       # personne d'autre ne le frappe pendant ce temps
	for k in ["attack", "jump", "dodge", "super"]:
		if buf.get(k, 0) > 0:
			buf[k] = 0
			struggle += 1
	if seizer == null or not is_instance_valid(seizer) or seizer.victim != self or not (seizer.spec in ["voie", "serres"]) or seizer.hp <= 0:
		# lâché (un équipier l'a frappé) : il retombe
		seizer = null
		vz = 0.0
		vx = 0.0
		bounced = true
		state = ST.AIRBORNE
	elif struggle >= STRUGGLE_MAX:
		var e := seizer
		seizer = null
		e.seize_broken()
		G.game.fx_text(gx, gy, 96, "LIBÉRÉ !", Color(0.5, 1.0, 0.8))
		state = ST.JUMP
		vz = 2.4
		vx = -e.facing * 2.2
		invuln = 40


## Jeté au milieu d'une voie : il vole en cloche et retombe pile entre les rails
func tossed(ty: float, dir: int) -> void:
	seizer = null
	state = ST.AIRBORNE
	anim_t = 0
	juggles = 0
	bounced = true
	vz = 3.0
	vx = dir * 1.6
	facing = -dir
	toss_n = maxi(1, int((vz + sqrt(vz * vz + 2.0 * G.GRAV * gz)) / G.GRAV))
	toss_vy = (ty - gy) / toss_n
	hp = maxi(1, hp - roundi(6 * G.foe_dmg))      # la chute seule ne tue pas : c'est la rame qui tue
	hit_flash = 8
	G.combo = 0


func release_grab() -> void:
	if held != null and is_instance_valid(held) and held.state == ST.GRABBED:
		held.state = ST.HITSTUN
		held.stun = 8
		held.vx = facing * 1.6
	held = null
	grab_act = ""


func _grab_hit(m_name: String, dir: int) -> void:
	# même effet qu'une touche normale (score, combo, jauge, étincelle, micro-pause), sur la seule victime tenue
	var m: Dictionary = Moves.get_move(m_name, hero_id)
	var f := facing
	facing = dir
	held.take_hit(self, m)
	facing = f
	hitstop = m.hitstop
	G.shake = maxf(G.shake, m.shake)
	G.combo += 1
	G.combo_timer = G.COMBO_WINDOW
	G.add_score(m.dmg * 5 + mini(G.combo, 50) * 2, self)
	meter = mini(G.METER_MAX, meter + roundi(m.meter * G.METER_GAIN))
	G.game.focus = held
	G.game.focus_t = 0
	G.game.fx_spark(held.gx, held.gy + 1, held.gz + held.body_h * 0.55, m.hitstop >= 8, held)


func _grab_tick() -> void:
	if held == null or not is_instance_valid(held) or held.state != ST.GRABBED:
		held = null
		state = ST.IDLE
		return
	timer += 1
	var front := gx + facing * _gdist()
	match grab_act:
		"snatch":
			# tiré contre lui en 8 images (accélère puis se plaque), un petit choc à l'arrivée
			var p := clampf(timer / 8.0, 0.0, 1.0)
			held.gx = lerpf(grab_from, front, 1.0 - pow(1.0 - p, 3.0))
			held.gy = lerpf(held.gy, gy, 0.35)
			held.gz = sin(p * PI) * 3.0
			if timer == 8:
				hitstop = 4
				G.shake = maxf(G.shake, 3.0)
				G.game.fx_dust(front, gy)
			if timer >= 12:
				grab_act = ""
				timer = 0
				grab_idle = 0
		"":
			grab_idle += 1
			# il se débat de plus en plus avant de se libérer
			var fight := clampf((grab_idle - (GRAB_FREE - 55)) / 55.0, 0.0, 1.0)
			held.gx = front + (sin(grab_idle * 1.9) * 2.2 * fight if fight > 0 else 0.0)
			held.gy = gy
			held.gz = 0.0
			if fight > 0 and grab_idle % 6 == 0:
				held.hit_flash = 2
			if buf.attack > 0:
				grab_idle = 0
				buf.attack = 0
				timer = 0
				if in_x == -facing:
					grab_act = "throw_b"        # arrière + attaque : par-dessus l'épaule
				elif in_x == facing:
					grab_act = "throw_f"        # avant + attaque : projeté devant
				else:
					grab_act = "knee"
			elif buf.dodge > 0 and dodge_cd == 0:
				start_dodge()
			else:
				# lâcher prise : s'éloigner (haut / bas, ou reculer sans frapper)
				grab_away = grab_away + 1 if (in_y != 0 or in_x == -facing) else 0
				if grab_away > 12:
					release_grab()
					state = ST.WALK
				elif grab_idle > GRAB_FREE:
					_grab_break_free()
		"knee":
			held.gx = front
			if timer == 6:
				grab_hits += 1
				if grab_hits >= 3:
					_grab_hit("grab_knee3", facing)
					held = null
				else:
					_grab_hit("grab_knee", facing)
					held.grabbed_by(self)     # reste tenu
			if timer >= 16:
				if held == null:
					state = ST.IDLE
					grab_act = ""
				else:
					grab_act = ""
					timer = 0
		"throw_f", "throw_b":
			var back := grab_act == "throw_b"
			var p := clampf(timer / 12.0, 0.0, 1.0)
			if back:
				# arc par-dessus Nyssa : de devant à derrière
				held.gx = gx + facing * _gdist() * cos(p * PI)
				held.gz = sin(p * PI) * 26.0
			else:
				held.gx = front + facing * p * 8.0
				held.gz = sin(p * PI) * 10.0
			if timer == 12:
				var dir := -facing if back else facing
				held.gz = 0.5
				_grab_hit("grab_throw", dir)
				held.thrown_by = self
				held = null
			if timer >= 26:
				if back:
					facing = -facing
				state = ST.IDLE
				grab_act = ""


func _near_pickup():
	var best = null
	for pk in get_tree().get_nodes_in_group("pickups"):
		if pk.kind != "eclat" and absf(pk.gx - gx) < 28 and absf(pk.gy - gy) < 14 and pk.gz < 2:
			if best == null or absf(pk.gx - gx) < absf(best.gx - gx):
				best = pk
	return best


func air_jump() -> void:
	# ANNULATION DE SAUT : après une touche en l'air, K relance Nyssa pour prolonger le jongle
	air_jump_ok = false
	if hit_confirm:
		air_count = 0                # annulation de jongle : les coups en l'air repartent
	hit_confirm = false
	move = null
	state = ST.JUMP
	vz = 6.2
	gz = maxf(gz, 1.0)
	anim_t = 0
	buf.jump = 0
	G.game.fx_wave(gx, gy)


func update_dive() -> void:
	var gravel := hero_id in ["gravel", "flic"]     # le Flic retombe sur ses rétrofusées, comme la comète de Walker
	if hero_id == "wu":
		_wu_dive_fx()
	if mframe <= move.startup:
		vz = 0.4
		gz += vz
		if gravel:
			# il arme : étincelles qui convergent vers lui
			if mframe % 2 == 0:
				var a := randf() * TAU
				var em: Fx = G.game._fx("ember", gx + cos(a) * 30.0, gy, gz + body_h * 0.5 + sin(a) * 26.0, 10)
				em.vel = Vector2(-cos(a) * 3.0, -sin(a) * 2.6)
			if mframe == move.startup:
				G.game._fx("flash", gx, gy, gz + body_h * 0.5, 10).size = 22.0
		return
	vz = -11.0
	gz += vz
	gx += facing * 1.5
	if gravel and gz > 0:
		# chute en comète : traînée de feu et braises
		G.game._fx("flare", gx, gy, gz + body_h * 0.75, 12).size = 22.0
		var em: Fx = G.game._fx("ember", gx + randf_range(-8, 8), gy, gz + body_h * randf_range(0.3, 1.0), 14)
		em.vel = Vector2(randf_range(-1.5, 1.5), randf_range(0.5, 2.0))
	if gz <= 0:
		gz = 0.0
		vz = 0.0
		vx = 0.0
		hit_list = []
		if not gravel:
			attack_check(Moves.get_move("dive_zone" if hero_id == "wu" else "dive_wave", hero_id))
		if not gravel and hero_id != "wu":
			_sands_impact()
		G.shake = max(G.shake, 7.0)
		G.game.fx_dust(gx - 24, gy)
		G.game.fx_dust(gx + 24, gy)
		G.game.fx_wave(gx, gy)
		state = ST.LAND
		timer = 34
		dive_landed = true
		move = null
		if gravel:
			_largage_impact()
		elif hero_id == "wu":
			_phoenix_impact(facing * 12.0)       # son corps est un peu en avant de son ancrage dans la planche de chute


# ------------------------------------------------------------------ supers de Wu
## ARME
func take_weapon(kind: String, uses: int) -> void:
	if weapon != "":
		_drop_weapon(false)
	weapon = kind
	weapon_uses = uses
	G.game.fx_text(gx, gy, body_h + 10, "BARRE DE FER", Color(1.0, 0.75, 0.4))


## La barre s'use quand elle frappe quelqu'un (pas dans le vide) ; au dernier coup porté, elle casse
var _bar_wore := false
func _bar_tick(m: Dictionary) -> void:
	if mframe == 1:
		_bar_wore = false
	if mframe == m.startup + 1:
		var tr: Fx = G.game._fx("ring", gx + facing * 46, gy, body_h * 0.55, 8)
		tr.size = 30
		tr.col = Color(1.0, 0.85, 0.6, 0.55)
	if mframe == m.startup + m.active and weapon_uses <= 0 and weapon == "bar":
		weapon = ""
		var x := gx + facing * 40
		G.game.fx_text(x, gy, body_h + 6, "CASSÉE !", Color(1.0, 0.5, 0.3))
		for k in 8:
			var e: Fx = G.game._fx("ember", x, gy, body_h * 0.6, 22)
			e.vel = Vector2(randf_range(-2.2, 2.2), randf_range(1.0, 3.5))
		G.shake = maxf(G.shake, 2.0)


## Renversé (ou mort) avec l'arme : elle tombe au sol avec ses coups restants
func _drop_weapon(fly := true) -> void:
	if weapon == "":
		return
	var pk := Pickup.new()
	pk.uses = weapon_uses
	pk.setup(weapon, gx, gy)
	if fly:
		pk.vz = 4.0
		pk.vx = -facing * 1.6
	else:
		pk.vz = 0.0
	G.game.world.add_child(pk)
	weapon = ""
	weapon_uses = 0


## Barre tenue en main : posée sur l'épaule au repos, balancée en arc pendant un coup
func _draw_weapon() -> void:
	if weapon != "bar" or anims.has("bar_idle"):
		return                               # Sheira et Walker : la barre est dans leurs planches
	if _bar_tex == null:
		_bar_tex = G.load_texture("res://assets/props/bar_hd.png")
	var ang := -2.35                     # repos : sur l'épaule, pointe vers l'arrière et le haut
	if state == ST.ATTACK and move != null and move.weapon == "bar":
		var m: Dictionary = move
		if mframe <= m.startup:
			ang = lerpf(-2.35, -2.75, float(mframe) / m.startup)              # armé
		elif mframe <= m.startup + m.active:
			ang = lerpf(-2.75, 0.45, float(mframe - m.startup) / m.active)    # balayage
		else:
			ang = lerpf(0.45, -2.35, clampf(float(mframe - m.startup - m.active) / m.recovery, 0.0, 1.0))
	elif state == ST.JUMP or state == ST.ATTACK:
		ang = -1.2
	var s := (50.0 * vis_scale) / _bar_tex.get_width()
	var pivot := Vector2(facing * 6.0, -body_h * 0.56 - roundf(gz))
	if state == ST.ATTACK and move != null and move.weapon == "bar" and mframe > move.startup and mframe <= move.startup + move.active + 3:
		# traînée du balayage : éventail clair entre l'armé et la position actuelle
		var reach := 48.0 * vis_scale
		var steps := 7
		var a0 := -2.75
		for k in steps:
			var t0 := lerpf(a0, ang, float(k) / steps)
			var t1 := lerpf(a0, ang, float(k + 1) / steps)
			var d0 := Vector2(cos(t0) * facing, sin(t0))
			var d1 := Vector2(cos(t1) * facing, sin(t1))
			var al := 0.2 + 0.7 * float(k) / steps
			draw_colored_polygon(PackedVector2Array([pivot + d0 * reach * 0.35, pivot + d0 * reach, pivot + d1 * reach, pivot + d1 * reach * 0.35]),
				Color(1.0, 0.95, 0.82, al))
	var tr := Transform2D(0.0, Vector2(facing, 1), 0.0, pivot) * Transform2D(ang, Vector2(s, s), 0.0, Vector2.ZERO)
	draw_set_transform_matrix(tr)
	var sz := _bar_tex.get_size()
	draw_texture_rect(_bar_tex, Rect2(Vector2(-sz.x * 0.12, -sz.y * 0.5), sz), false)
	draw_set_transform(Vector2.ZERO)


## COUP CHARGÉ : on garde l'attaque enfoncée (au sol, debout, en marchant ou après un premier coup), le héros
## s'illumine ; relâchée une fois la charge pleine, elle lance le sort. Renvoie true si le sort vient de partir.
func _update_charge() -> bool:
	var holding: bool = prev_held.get("attack", false)
	var jab: bool = state == ST.ATTACK and move != null and move.name in ["jab1", "jab2", "jab3"]
	var can: bool = gz <= 0 and weapon == "" and (state == ST.IDLE or state == ST.WALK or jab) and _skill("charge")
	if holding and can:
		charge_t += 1
		var col: Color = CHARGE_COL.get(hero_id, Color(1, 0.8, 0.4))
		if charge_t > 10 and charge_t % 3 == 0:
			var mo: Fx = G.game._fx("mote", gx + randf_range(-16, 16), gy, randf_range(0, 20), 26)
			mo.col = col
			mo.vel = Vector2(randf_range(-0.3, 0.3), randf_range(1.2, 2.2))
		if charge_t == CHARGE_FULL:
			var fl: Fx = G.game._fx("flash", gx, gy, body_h * 0.55, 12)
			fl.size = 22
			fl.gold = hero_id == "wu"
			var r: Fx = G.game._fx("ring", gx, gy, 0, 18)
			r.size = 34
			r.col = Color(col, 0.9)
		if charge_t > CHARGE_FULL and charge_t % 12 == 0:
			var r2: Fx = G.game._fx("ring", gx, gy, 0, 14)
			r2.size = 24
			r2.col = Color(col, 0.6)
		return false
	var fire: bool = not holding and charge_t >= CHARGE_FULL and can
	charge_t = 0
	if fire:
		buf.attack = 0
		if in_x != 0:
			facing = in_x
		move_start("charge_spell")
		return true
	return false


## Sort du coup chargé : effet propre au héros, lancé à la fin de l'élan
func _spell_fx(m: Dictionary) -> void:
	var g = G.game
	var col: Color = CHARGE_COL.get(hero_id, Color(1, 0.8, 0.4))
	if mframe == 1:
		var r: Fx = g._fx("ring", gx, gy, 0, m.startup + 6)
		r.size = 40
		r.col = Color(col, 0.95)
	if hero_id == "gravel" and mframe == 4:
		# la grenade part tôt et vole pendant le reste de l'élan
		var gr: Fx = g._fx("grenade", gx + facing * 10, gy, body_h * 0.7, m.startup - 3)
		gr.dir = facing
		gr.travel = 100.0 * vis_scale
		gr.size = 40.0
	if mframe != m.startup:
		return
	G.shake = maxf(G.shake, 2.5)
	match hero_id:
		"gravel":
			pass
		"meca", "barbare":
			Heroines.shot(self, m)
		"marius", "muet":
			Caches.shot(self, m)
		"flic":
			# Sommation : un trait bleu file le long de la rue, des anneaux paralysants en cascade
			for i in 7:
				var r: Fx = g._fx("ring", gx + facing * (24 + i * 42) * vis_scale, gy, body_h * 0.55, 16)
				r.size = 18
				r.col = Color(0.45, 0.8, 1.0, 0.9)
				r.delay = i * 2
			g._fx("flash", gx + facing * 22 * vis_scale, gy, body_h * 0.62, 8).size = 18.0
		"wu":
			var ch: Fx = g._fx("chi", gx + facing * 14, gy, body_h * 0.8, m.active + 4)
			ch.dir = facing
			ch.travel = m.travel * vis_scale
			ch.size = 20.0
			_gold_ring(gx + facing * 14, gy, 40, 0, 16)
		_:
			var sb: Fx = g._fx("sandblade", gx + facing * 12, gy, 0, m.active + 4)
			sb.dir = facing
			sb.travel = m.travel * vis_scale
			sb.size = 34.0
			for i in 6:
				var d: Fx = g._fx("dust", gx + facing * (10 + i * 8), gy, 0, 20)
				d.delay = i * 2


## Mortier de Walker : explosion à l'arrivée de la grenade
func _mortar_blast(m: Dictionary) -> void:
	var x := gx + facing * 110.0 * vis_scale
	var g = G.game
	g.fx_sheet("explosion", x, gy + 4, 130, facing < 0)
	var r: Fx = g._fx("ring", x, gy, 0, 20)
	r.size = 70
	r.col = Color(1.0, 0.6, 0.2, 0.9)
	var cr: Fx = g._fx("crack", x, gy, 0, 50)
	cr.size = 34
	for i in 10:
		var e: Fx = g._fx("ember", x, gy, 10, 30)
		e.vel = Vector2(randf_range(-2.5, 2.5), randf_range(2.0, 5.0))


## Attaque plongée arrivée au sol (sans rebond de jongle) : onde de choc qui renverse autour, poussière, secousse
func _dive_impact() -> void:
	attack_check(Moves.get_move("dive_land", hero_id))
	G.game.fx_dust(gx - 10, gy)
	G.game.fx_dust(gx + 10, gy)
	var r: Fx = G.game._fx("ring", gx, gy, 0, 16)
	r.size = 44
	r.col = Color(1.0, 0.82, 0.3, 0.9) if hero_id == "wu" else Color(1.0, 0.93, 0.8, 0.85)
	G.shake = maxf(G.shake, 4.0)


func _gold_ring(x: float, y: float, size: float, delay: int, life := 22, violet := false) -> void:
	var r: Fx = G.game._fx("ring", x, y, 0, life)
	r.size = size
	r.col = Color(0.72, 0.38, 1.0, 0.95) if violet else Color(1.0, 0.82, 0.3, 0.95)
	r.delay = delay


var _aura_fx: Fx = null


## Coup porté avec une lame : les sabres de Sheira, la hache de Lagertha (pas avec la barre de fer en main)
func blade_move(m: Dictionary) -> bool:
	if hero_id == "barbare" and m.name in ["jab1", "jab3", "dash_slide"]:       # hampe et épaule : pas de lame
		return false
	return hero_id in ["nyssa", "barbare"] and weapon == "" and m.get("weapon", "") != "bar" and not m.get("throw", false)


const GRAVEL_SHOTS := [0, 4, 9, 13]      # images de la Salve où part un coup de feu
var _shot_fi := -1
const FIST_DX := 34.0      # Bu : distance de ses poings tendus au centre de son corps (planche super_spin)


func _wu_spin_fx(m: Dictionary) -> void:
	var g = G.game
	if is_instance_valid(_aura_fx):
		_aura_fx.position.x = gx        # le cercle suit Bu quand il avance pendant la rafale
	var mid := gz + body_h * 0.55
	var fist := gx + facing * FIST_DX               # ses poings : tous les effets partent de là, vers l'avant
	G.super_flash = maxi(G.super_flash, 11)      # le décor reste sombre pendant toute la rafale
	if mframe <= m.startup:
		# il concentre son souffle : étincelles d'or qui convergent, cercle au sol
		for i in 2:
			var a := randf() * TAU
			var em: Fx = g._fx("ember", gx + cos(a) * 34.0, gy, mid + sin(a) * 30.0, 10)
			em.vel = Vector2(-cos(a) * 3.4, -sin(a) * 3.0)
			em.gold = true
		if mframe == 1:
			# sort (vidéo Higgsfield) : souffle d'or et violet qui converge, cercle de runes, colonne de feu derrière lui
			# (dessinée un peu plus bas que sa profondeur : le cercle entoure ses pieds, la colonne reste derrière lui)
			_aura_fx = g.fx_sheet("wu_aura", gx, gy - 6, 190.0)
			if _aura_fx != null:
				_aura_fx.dy = 14.0
		if mframe == m.startup:
			var f: Fx = g._fx("flash", fist, gy, mid, 12)
			f.size = 30.0
			f.gold = true
			_gold_ring(gx, gy, 90.0, 0)
			G.shake = maxf(G.shake, 5.0)
		return
	if mframe < m.startup + m.active:
		# rafale : cent paumes d'énergie et sceaux d'or (vidéo Higgsfield) qui filent devant lui
		if mframe == m.startup + 1:
			g.fx_sheet("wu_palms", fist, gy + 1, 84.0, facing < 0, true)      # paumes et sceaux recolorés en violet
		# ses bras s'embrasent de violet : flammes le long des avant-bras, poings fantômes qui partent à toute vitesse
		var arm_z := gz + body_h * 0.62
		for k in 2:
			var fl: Fx = g._fx("flare", gx + facing * randf_range(10.0, FIST_DX + 4.0), gy, arm_z + randf_range(-7.0, 7.0), 9)
			fl.size = randf_range(12.0, 20.0)
			fl.violet = true
		if mframe % 2 == 0:
			var pf: Fx = g._fx("fist", fist - facing * 6.0, gy, arm_z + randf_range(-9.0, 9.0), 8)
			pf.size = randf_range(26.0, 40.0)
			pf.dir = facing
			pf.violet = true
		if mframe % 3 == 0:
			var em: Fx = g._fx("ember", fist + facing * randf_range(0, 28), gy, gz + body_h * randf_range(0.45, 0.75), 14)
			em.vel = Vector2(facing * randf_range(2.0, 4.0), randf_range(-0.5, 1.5))
			em.violet = true


func _wu_finish_fx() -> void:
	var g = G.game
	var mid := gz + body_h * 0.55
	G.shake = maxf(G.shake, 11.0)
	G.super_flash = 14
	# dragon d'or : il sort du dernier poing de Bu, tête la première, déroule tout son corps d'écailles
	# puis traverse l'écran en ondulant ; la queue sort en dernier
	g.fx_wyrm(gx + facing * FIST_DX, gy + 2, mid, 190.0, facing, 9.0)
	var f: Fx = g._fx("flash", gx + facing * FIST_DX, gy, mid, 12)
	f.size = 26.0
	f.gold = true
	for k in 3:
		_gold_ring(gx + facing * 40, gy, 70.0 + k * 45.0, k * 4)
	for i in 22:
		var a := randf_range(-0.7, 0.7)
		var em: Fx = g._fx("ember", gx + facing * 40, gy, mid, randi_range(20, 34))
		em.vel = Vector2(facing * cos(a) * randf_range(3.0, 7.0), sin(a) * randf_range(2.0, 5.0) + 1.0)
		em.gold = true


func _wu_dive_fx() -> void:
	var g = G.game
	var mid := gz + body_h * 0.5
	G.super_flash = maxi(G.super_flash, 11)
	if mframe <= move.startup:
		# il s'élève : flammes dorées qui convergent, ailes qui s'ouvrent
		var em: Fx = g._fx("ember", gx + randf_range(-30, 30), gy, mid + randf_range(-26, 26), 10)
		em.vel = Vector2(randf_range(-1, 1), 2.5)
		em.gold = true
		var w: Fx = g._fx("wings", gx, gy - 1, mid + 10, 3)
		w.size = 30.0 + 70.0 * float(mframe) / move.startup
		w.dir = facing
		if mframe == move.startup:
			var f: Fx = g._fx("flash", gx, gy, mid, 12)
			f.size = 30.0
			f.gold = true
		return
	if gz > 0:
		# piqué de feu : ailes de phénix déployées, traînée de comète dorée
		var w: Fx = g._fx("wings", gx - facing * 6, gy - 1, gz + body_h * 0.7, 3)
		w.size = 100.0
		w.dir = facing
		var fl: Fx = g._fx("flare", gx, gy, gz + body_h * 0.6, 12)
		fl.size = 36.0
		fl.gold = true
		for i in 2:
			var em: Fx = g._fx("ember", gx + randf_range(-14, 14), gy, gz + body_h * randf_range(0.3, 1.0), 16)
			em.vel = Vector2(randf_range(-2.0, 2.0), randf_range(0.5, 3.0))
			em.gold = i == 0


## Retombée du super aérien de Sheira : gerbe d'impact et anneaux turquoise, centrés sur elle
func _sands_impact() -> void:
	var g = G.game
	G.shake = maxf(G.shake, 11.0)
	G.super_flash = maxi(G.super_flash, 8)
	g.fx_sheet("hit_heavy", gx, gy + 4, 150.0, facing < 0)
	var f: Fx = g._fx("flash", gx, gy, 14, 12)
	f.size = 40.0
	for k in 3:
		_gold_ring(gx, gy, 60.0 + k * 40.0, k * 4)
	var cr: Fx = g._fx("crack", gx, gy, 0, 60)
	cr.size = 56.0
	for i in 24:
		var a := randf_range(PI * 1.05, TAU * 0.98)
		var em: Fx = g._fx("ember", gx, gy, 10, randi_range(24, 40))
		em.vel = Vector2(cos(a) * randf_range(1.2, 4.0), -sin(a) * randf_range(2.0, 5.5))


func _phoenix_impact(dx := 0.0) -> void:
	var g = G.game
	var cx: float = gx + dx          # point de chute : toute la fumée violette part de là
	G.shake = maxf(G.shake, 13.0)
	G.super_flash = 14
	g.fx_sheet("fire_burst", cx, gy + 6, 150.0, facing < 0, true)
	var f: Fx = g._fx("flash", cx, gy, 14, 14)
	f.size = 46.0
	f.violet = true
	for k in 4:
		_gold_ring(cx, gy, 40.0 + k * 26.0, k * 4, 26, true)     # anneaux serrés : tout part du point de chute
	var cr: Fx = g._fx("crack", cx, gy, 0, 70)
	cr.size = 70.0
	for side in [-1, 1]:
		for k in 3:
			var p: Fx = g._fx("pillar", cx + side * (30.0 + k * 34.0), gy, 0, 26)
			p.size = 120.0 - k * 22.0
			p.delay = 3 + k * 4
			p.violet = true
			p.position.x = cx + side * (14.0 + k * 16.0)     # serrés autour de lui : la retombée reste sur le héros
	for i in 32:
		var a := randf_range(PI * 1.05, TAU * 0.98)
		var em: Fx = g._fx("ember", cx, gy, 10, randi_range(26, 46))
		em.vel = Vector2(cos(a) * randf_range(1.5, 5.5), -sin(a) * randf_range(2.5, 7.0))
		em.violet = i % 3 != 0
		em.gold = not em.violet


## Super aérien de Gravel : l'impact de la crosse déclenche une explosion, puis une salve de piliers de feu
## qui court sur le sol des deux côtés et frappe ce qu'elle traverse
var blast_chain: Array = []     # [image de déclenchement, x] (x = "wave" : le souffle principal)
const DIVE_WAVE_DELAY := 5      # images entre le contact au sol et le souffle (explosion à pleine taille)
var blast_t := 0


func _largage_impact() -> void:
	var g = G.game
	G.shake = maxf(G.shake, 14.0)
	G.super_flash = maxi(G.super_flash, 6)
	# vraie explosion (planche tirée d'une vidéo, en additif), derrière lui
	var cop := hero_id == "flic"      # Kade-Cop : flammes bleues de police
	g.fx_sheet("explosion", gx, gy - 3, 205.0, facing < 0, false, cop)   # juste derrière lui (tri par profondeur)
	for i in 26:
		var a := randf_range(PI * 1.05, TAU * 0.98)
		var em: Fx = g._fx("ember", gx, gy, 10, randi_range(26, 44))
		em.vel = Vector2(cos(a) * randf_range(1.5, 5.0), -sin(a) * randf_range(2.5, 6.5))
		em.blue = cop
	for i in 6:
		var sm: Fx = g._fx("smoke", gx + randf_range(-30, 30), gy - 1, randf_range(4, 20), randi_range(50, 80))
		sm.size = randf_range(14, 24)
		sm.vel = Vector2(randf_range(-0.3, 0.3), 0)
		sm.delay = randi_range(4, 14)
	blast_t = 0
	# le souffle frappe quand l'explosion est à pleine taille (pas avant : on doit voir la boule de feu les projeter)
	blast_chain = [[DIVE_WAVE_DELAY, "wave"]]
	for k in range(1, 4):
		for side in [-1, 1]:
			blast_chain.append([DIVE_WAVE_DELAY + k * 5, gx + side * (4.0 + k * 7.0)])     # concentrés sur le point de chute


func _tick_blast_chain() -> void:
	if blast_chain.is_empty():
		return
	blast_t += 1
	var g = G.game
	for b in blast_chain.duplicate():
		if blast_t < b[0]:
			continue
		blast_chain.erase(b)
		if b[1] is String:
			hit_list = []
			attack_check(Moves.get_move("dive_zone", hero_id))
			G.shake = maxf(G.shake, 12.0)
			continue
		var x: float = b[1]
		if g.fx_sheet("fire_pillar", x, gy, randf_range(105.0, 130.0), randf() < 0.5) == null:
			g.fx_sheet("fire_burst", x, gy + 7, randf_range(56.0, 72.0), randf() < 0.5, false, hero_id == "flic")   # pied fondu, enfoncé sous le sol
		for i in 5:
			var em: Fx = g._fx("ember", x, gy, 6, randi_range(20, 32))
			em.vel = Vector2(randf_range(-1.6, 1.6), randf_range(3.0, 6.0))
			em.blue = hero_id == "flic"
		G.shake = maxf(G.shake, 4.0)
		# la flamme frappe ce qui se trouve dessus (une seule fois par pilier)
		var m: Dictionary = Moves.get_move("dive_blast", hero_id)
		var f := facing
		facing = 1 if x >= gx else -1
		for t in targets():
			if not is_instance_valid(t) or t.state == ST.DEAD or t.invuln > 0 or t is Player:
				continue
			if absf(t.gx - x) < 16.0 and absf(t.gy - gy) < G.DEPTH_TOL + 12.0 and t.gz < 40.0 and t.state != ST.GETUP:
				t.take_hit(self, m)
				g.fx_spark(t.gx, t.gy + 1, t.gz + t.body_h * 0.5, true, t)
				G.combo += 1
				G.combo_timer = G.COMBO_WINDOW
				G.add_score(m.dmg * 5 + mini(G.combo, 50) * 2, self)
		facing = f


# ------------------------------------------------------------------ boucle
var step_t := -1               # moitié du cycle de marche en cours (un pas à chaque changement)
var rewind_offer := 0          # dernière vie : question « rembobiner ou terminer » ouverte tant que > 0 (attend la réponse)
var rewind_asked := false       # la question n'est posée qu'une fois par chute
const REWIND_OFFER := 300
const OFFER_ARM := 30          # la question s'affiche d'abord ; on ne peut y répondre qu'après ce délai
var ultra_anim := ""            # Ultra : pose imposée par la chorégraphie (game._ultra_tick)
var ultra_fi := 0
var ultra_rot := 0.0            # Ultra de Kade-Cop : buste incliné vers le sol pendant le vol (radians)
var ultra_jet := 0.0            # poussée des rétrofusées de ses bottes (0 : éteintes)
const JET_FEET := {"point": [Vector2(-7, -3), Vector2(8, -2)], "default": [Vector2(-5, -1), Vector2(6, -2)]}


func _physics_process(_d: float) -> void:
	if G.game != null and G.game.ultra_t > G.game.ULTRA_OUT:
		sync_node()      # Ultra : le héros qui la lance est piloté par la chorégraphie, les autres sont figés
		return
	if cine != "":
		_cine_tick()
		sync_node()
		return
	input_update(hitstop > 0)
	if hitstop > 0:
		hitstop -= 1
		sync_node()
		return
	var prev_state := state
	var prev_move = move
	var prev_running := running
	common_tick()
	if state == ST.GRABBED:
		_seized_tick()
		anim_t += 1
		sync_node()
		return
	if vault_t > 0:
		_vault_tick()
		sync_node()
		return
	_tick_blast_chain()
	dodge_cd = maxi(0, dodge_cd - 1)
	taunt_cd = maxi(0, taunt_cd - 1)
	if weapon != "" and state in [ST.AIRBORNE, ST.KNOCKDOWN, ST.DEAD]:
		_drop_weapon()
	if _try_ultra():
		sync_node()
		return
	if _update_charge():
		sync_node()
		return
	var spd_x := (3.4 if running else 2.1) * spd_mul
	var spd_y := 1.5 * spd_mul
	# bruits de pas : un son par pied posé, calé sur l'animation (deux pieds par cycle de marche ou de course),
	# les deux pas sur terre en alternance ; dans une flaque, le pas dans l'eau
	if state == ST.WALK and gz <= 0 and visible:
		var cf: Array = current_frame()
		var half := int(float(cf[1]) * 2.0 / float(anims[cf[0]].frames))
		if half != step_t:
			Audio.step(G.game != null and G.game.in_water(gx, gy))
			step_t = half
	else:
		step_t = -1

	match state:
		ST.IDLE, ST.WALK:
			if buf.grab > 0 and _start_grab_near():
				pass
			elif buf.grab > 0:
				# personne à portée : il fait quand même le geste d'attraper, dans le vide
				buf.grab = 0
				state = ST.PICKUP
				timer = 14
				pick_target = null
				grab_whiff = true
				vx = 0.0
				if in_x != 0: facing = in_x
			elif not try_ground_actions():
				vx = in_x * spd_x
				gx += vx
				gy += in_y * spd_y
				if in_x != 0: facing = in_x
				state = ST.WALK if (in_x != 0 or in_y != 0) else ST.IDLE
				_try_grab()

		ST.JUMP:
			gx += vx
			gz += vz
			vz -= G.grav
			if in_x != 0: vx = lerpf(vx, in_x * 2.1, 0.08)
			if buf.super > 0 and meter >= G.METER_BAR:
				buf.super = 0
				move_start("super_dive")
			elif buf.attack > 0 and in_y > 0:
				buf.attack = 0
				move_start("spike")          # ↓+J en l'air : attaque plongée
			elif buf.attack > 0 and air_count < 3:
				buf.attack = 0
				air_count += 1
				if in_x != 0: facing = in_x
				move_start("air_kick")
			elif buf.jump > 0 and air_jump_ok and _skill("dsaut"):
				air_jump()                   # double saut (une fois par envol, compétence achetée chez Marius)
			elif gz <= 0:
				gz = 0.0
				vz = 0.0
				state = ST.LAND
				timer = 4
				land_seq = []
				G.game.fx_dust(gx, gy)

		ST.ATTACK:
			_update_attack()

		ST.HITSTUN:
			stun -= 1
			gx += vx
			vx *= 0.85
			if buf.dodge > 0 and dodge_cd == 0:
				start_dodge()
			elif stun <= 0:
				state = ST.IDLE

		ST.AIRBORNE:
			if toss_n > 0:
				toss_n -= 1
				gy += toss_vy
			air_physics()

		ST.KNOCKDOWN:
			timer -= 1
			if buf.dodge > 0 and timer < 30:
				start_dodge()
				invuln = 24
			elif timer <= 0:
				state = ST.GETUP
				timer = 20
				invuln = 34

		ST.GETUP:
			timer -= 1
			if timer <= 0: state = ST.IDLE

		ST.TAUNT:
			if check_with != null:
				_check_tick()
			else:
				_taunt_tick()
		ST.DODGE:
			gx += vx
			gy += dodge_vy
			vx *= 0.92
			dodge_vy *= 0.92
			timer -= 1
			if timer <= 0:
				state = ST.IDLE
				vx = 0.0

		ST.PICKUP:
			timer -= 1
			if timer == 12 and is_instance_valid(pick_target):
				pick_target.collect(self)
				pick_target = null
			if timer <= 0:
				state = ST.IDLE
				grab_whiff = false

		ST.LAND:
			timer -= 1
			if timer <= 0:
				state = ST.IDLE
				dive_landed = false
				land_seq = []

		ST.GRAB:
			_grab_tick()

		ST.DEAD:
			# dernière vie : on DEMANDE au joueur s'il rembobine ou termine la partie ; rien ne se décide tout seul
			# (pas de compte à rebours, et les touches encore enfoncées au moment du coup fatal ne comptent pas)
			if timer == 70 and rewind_offer == 0 and not rewind_asked and lives == 1 and not bot and not G.game.training and not G.demo:
				rewind_asked = true
				rewind_offer = REWIND_OFFER
			if rewind_offer > 0:
				rewind_offer = maxi(1, rewind_offer - 1)
				var armed := REWIND_OFFER - rewind_offer >= OFFER_ARM
				if not armed:
					buf.attack = 0
					buf.jump = 0
					buf.dodge = 0
				elif buf.attack > 0 and G.game.can_rewind(self):
					buf.attack = 0
					rewind_offer = 0
					if G.game.try_rewind(self):
						rewind_asked = false
						return                          # le temps recule à la place
				elif buf.jump > 0:
					buf.jump = 0
					rewind_offer = 0                    # « terminer la partie » : le joueur a choisi
				if rewind_offer > 0:
					return
			timer -= 1
			alpha = 0.0 if fell else maxf(0.3, timer / 70.0)
			if timer <= 0 and lives <= 1:
				# plus d'essai : ce joueur quitte le terrain ; fin de partie quand plus personne ne tient debout
				lives = 0
				if pidx == 0:
					G.lives = 0
				visible = false
				timer = 1 << 30
				G.game.check_game_over()
			elif timer <= 0:
				lives -= 1
				lives_lost += 1
				if G.demo:
					print("[vie] f=%d vague=%d x=%d y=%d pv=%d etat=%s" % [G.game.frame, G.game.wave_i, gx, gy, hp, ST.keys()[state]])
				if pidx == 0:
					G.lives = lives
				G.lives_lost += 1
				hp = hp_max
				alpha = 1.0
				state = ST.GETUP
				timer = 20
				invuln = 120
				if fell:
					# sorti d'un trou ou du vide : il retombe du ciel, sur ses pieds
					fell = false
					state = ST.JUMP
					gz = 170.0
					vz = -1.0
					Audio.cue("slide", -8.0)
				meter = maxi(meter, G.METER_BAR)
				G.game.fx_text(gx, gy, 86, "DEBOUT !", Color.WHITE)

	if gz <= 0 and state != ST.JUMP and state != ST.ATTACK:
		air_jump_ok = true
		hit_confirm = false
	gx = clampf(gx, G.arena_l + 12, G.arena_r - 12)
	if state != prev_state or move != prev_move or (state == ST.WALK and running != prev_running):
		anim_t = 0
	else:
		anim_t += 1
	sync_node()


func _update_attack() -> void:
	mframe += 1
	var m: Dictionary = move
	if m.name == "super_dive":
		update_dive()
		return
	# demi-tour instantané pendant un coup : le coup part du côté où le joueur se tourne
	# (pas pendant les supers ni le placage, qui gardent leur direction)
	if in_x != 0 and in_x != facing and not m.get("is_super", false) and m.name != "dash_slide":
		facing = in_x
		vx = -vx
	# attaque plongée : suspendu le temps de l'élan, puis plongée en diagonale vers le sol
	if m.spike:
		if mframe <= m.startup:
			vz = 0.0
			vx *= 0.6
		elif mframe == m.startup + 1:
			vz = m.dive_vz
			vx = facing * m.dive_vx
			G.game.fx_dust(gx, gy)
	gx += vx
	if m.air:
		gz += vz
		vz -= G.grav * (1.0 if m.name == "rising" else 0.85)
	else:
		vx *= m.friction
	if m.weapon == "bar":
		_bar_tick(m)
	if m.name == "charge_spell":
		_spell_fx(m)
		if hero_id == "gravel" and mframe == m.startup + 1:
			_mortar_blast(m)
	# Salve de Walker : un coup de fusil à pompe à chaque éclair de bouche de sa planche (images 0, 4, 9 et 13)
	if m.name == "super_spin" and hero_id == "gravel" and mframe > m.startup:
		var fi: int = current_frame()[1]
		if mframe == m.startup + 1:
			_shot_fi = -1      # le 1er éclair de bouche sonne tout de suite
		if fi != _shot_fi and fi in GRAVEL_SHOTS:
			Audio.cue("shotgun", -2.0, 0.05)
		_shot_fi = fi
	# Cent poings du dragon (Wu) : aura, rafale de poings fantômes, dernier poing qui libère un dragon d'or
	# Tolérance zéro (le Flic) : anneaux électriques autour de lui, puis une décharge finale qui projette
	if m.name == "super_spin" and hero_id == "flic" and mframe > m.startup:
		if mframe % 6 == 0:
			var rr: Fx = G.game._fx("ring", gx, gy, 0, 18)
			rr.size = 60 + (mframe % 18) * 3
			rr.col = Color(0.45, 0.8, 1.0, 0.85)
			G.game._fx("flare", gx + randf_range(-60, 60), gy, randf_range(10, body_h), 8).size = 14.0
		if mframe == m.startup + m.active:
			hit_list = []
			attack_check(Moves.get_move("super_finish", hero_id))
			G.game.fx_wave(gx, gy)
			G.shake = maxf(G.shake, 8.0)
	# Tourbillon de fer (Lagertha) : la hache balaie tout autour, un dernier tour projette
	if m.name == "super_spin" and hero_id == "barbare" and mframe > m.startup:
		if mframe % 7 == 0:
			var rr: Fx = G.game._fx("ring", gx, gy, 0, 16)
			rr.size = 84.0 + (mframe % 14)
			rr.col = Color(1.0, 0.62, 0.3, 0.8)
			G.game.fx_dust(gx + randf_range(-50, 50), gy)
			Audio.whiff(2)
		if mframe == m.startup + m.active:
			hit_list = []
			attack_check(Moves.get_move("super_finish", hero_id))
			G.game.fx_wave(gx, gy)
			G.shake = maxf(G.shake, 9.0)
	# Marteau-piqueur (Mary), Engrenage (Marius), Bataille de tartes (Le Muet) : scripts/caches.gd
	if m.name == "super_spin" and hero_id in ["meca", "marius", "muet"] and mframe > m.startup:
		Caches.super_fx(self, m)
	if m.name == "super_spin" and hero_id == "wu":
		_wu_spin_fx(m)
		if mframe == m.startup + m.active:
			hit_list = []
			attack_check(Moves.get_move("super_finish", hero_id))
			_wu_finish_fx()
	if move_is_active():
		if m.multihit > 0 and (mframe - m.startup) % m.multihit == 0:
			hit_list = []
		# plongée : on note qui était déjà en l'air avant le coup (jongle -> rebond)
		var was_air := {}
		if m.spike:
			for tg in targets():
				if is_instance_valid(tg):
					was_air[tg] = tg.gz > 8
		var n_before := hit_list.size()
		var landed := attack_check()
		# coup de lame dans le vide : la lame fend l'air ; si elle touche, c'est le son d'impact (take_hit)
		if mframe == m.startup + 1 and blade_move(m) and hit_list.size() == n_before:
			Audio.cue("sword", -4.0, 0.08)
		elif mframe == m.startup + 1 and hit_list.is_empty() and (weapon == "bar" or m.get("weapon", "") == "bar"):
			Audio.cue("melee", -4.0, 0.08)        # barre de fer dans le vide
		elif mframe == m.startup + 1 and hit_list.is_empty() and not m.is_super:
			Audio.whiff(2 if m.hitstop >= 10 else (1 if m.hitstop >= 7 else 0))
		if landed > 0 and m.get("weapon", "") == "bar" and not _bar_wore:
			weapon_uses -= 1         # usure : un coup de barre qui touche
			_bar_wore = true
		if landed > 0 and m.air:
			hit_confirm = true
			var juggle := false
			for k in range(n_before, hit_list.size()):
				if was_air.get(hit_list[k], false):
					juggle = true
			if m.spike and juggle:
				vz = maxf(vz, 3.0)        # ennemi en l'air : petit rebond dessus, la plongée s'arrête pour enchaîner
				vx *= 0.3
				mframe = maxi(mframe, m.startup + m.active)
	# ANNULATIONS au sol : chaîne -> coup suivant, saut -> lanceur, super -> super
	if not m.air and not m.is_super and mframe >= m.cancel_from:
		if buf.super > 0 and meter >= G.METER_BAR:
			buf.super = 0
			move_start("super_spin")
			return
		if buf.jump > 0:
			buf.jump = 0
			buf.attack = 0
			air_count = 0
			move_start("rising")
			return
		if buf.attack > 0 and in_y > 0 and in_x == 0 and m.name != "scoop":
			buf.attack = 0
			move_start("scoop")
			return
		if m.next != "" and buf.attack > 0:
			buf.attack = 0
			if in_x != 0: facing = in_x
			# la barre vient de casser : on repart à mains nues
			move_start("jab1" if m.weapon == "bar" and weapon == "" else m.next)
			return
	# enchaînements aériens
	var back: int = ceili(m.recovery * Moves.AIR_BACK) if m.name == "air_kick" else 0      # la jambe (ou l'arme) revient d'abord
	if m.air and mframe > m.startup + m.active + back and gz > 6:
		if buf.jump > 0 and air_jump_ok and hit_confirm:
			air_jump()
			return
		if buf.attack > 0 and in_y > 0 and m.name != "spike":
			buf.attack = 0
			move_start("spike")
			return
		if buf.attack > 0 and air_count < 3:
			buf.attack = 0
			air_count += 1
			if in_x != 0: facing = in_x
			move_start("air_kick")
			return
		if buf.super > 0 and meter >= G.METER_BAR:
			buf.super = 0
			move_start("super_dive")
			return
	if m.air and gz <= 0 and mframe > 2:
		var dive_hit_ground: bool = m.spike and mframe > m.startup and mframe <= m.startup + m.active
		gz = 0.0
		vz = 0.0
		vx = 0.0
		if dive_hit_ground:
			_dive_impact()
		state = ST.LAND
		timer = 6
		land_seq = []
		var sq := _air_seq(m)
		if m.name == "air_kick" and not sq.is_empty():
			# touché terre en plein coup : il finit quand même son geste avant de se redresser
			var done := clampf(float(mframe - m.startup - m.active) / m.recovery, 0.0, 1.0)
			land_seq = sq[2].slice(int(done * sq[2].size()))
			if not land_seq.is_empty():
				timer = LAND_TAIL + 6
		move = null
		G.game.fx_dust(gx, gy)
		return
	# COMBO MORTEL : après une relance parfaite, bouger ou frapper abrège la fin du geste
	var early: bool = quick and not m.air and not m.is_super and mframe >= m.startup + m.active + 8 and (in_x != 0 or buf.attack > 0 or buf.jump > 0)
	if mframe >= move_total() or early:
		# placage : le corps a avancé dans la planche, la position le rejoint (pas de retour en arrière)
		if m.name == "dash_slide" and anims.has(m.anim) and anims[m.anim].has("root_end"):
			gx = clampf(gx + facing * float(anims[m.anim].root_end) * vis_scale, G.arena_l + 12, G.arena_r - 12)
		move = null
		if gz > 0:
			state = ST.JUMP
		else:
			state = ST.IDLE
			vx = 0.0


# ------------------------------------------------------------------ animation
func _loop(n: String, t: int) -> Array:
	var a: Dictionary = anims[n]
	return [n, int(t * a.fps / 60.0) % int(a.frames)]


func _once(n: String, t: int) -> Array:
	var a: Dictionary = anims[n]
	return [n, mini(int(t * a.fps / 60.0), int(a.frames) - 1)]


func _over(n: String, p: float) -> Array:
	var a: Dictionary = anims[n]
	return [n, clampi(int(p * a.frames), 0, int(a.frames) - 1)]


const LAND_TAIL := 9


## Suite de poses d'un coup aérien (vide : la planche se déroule normalement)
func _air_seq(m: Dictionary) -> Array:
	var q: Array = Moves.AIR_SEQ.get(hero_id + ":" + m.name, [])
	if q.is_empty() or not (anims.has("jump") and anims.has("air_attack") and anims.has("launcher")):
		return []
	return q


## En l'air sans frapper : seulement les images propres de la planche de saut
func _jump_frame() -> Array:
	match hero_id:
		"wu":        # jambes repliées au sommet, il les déplie pour monter et descendre (l'image 0 est un coup de pied)
			return ["jump", 4 if absf(vz) > 3.4 else 2]
		"nyssa":     # les premières gardent un reste de lame
			return ["jump", 5]
		"gravel":
			return ["jump", 2 + (anim / 8) % 4]
		"barbare":   # au-delà, cape et tresse sont coupées en haut de l'image
			return ["jump", [0, 1, 2, 3, 2, 1][(anim / 4) % 6]]
	return _loop("jump", anim)


## Choisit l'animation et l'image selon l'état. Les coups sont calés sur leurs phases
## (préparation / frappe / récupération) pour que l'image d'impact tombe pile sur la hitbox.
func current_frame() -> Array:
	if ultra_anim != "" and anims.has(ultra_anim):
		return [ultra_anim, ultra_fi]
	if fall_on:
		if fall_p < 0.0:
			if hero_id == "flic":
				return _loop("jump", anim)          # ses poses touchées sont pleines d'éclairs : il tombe droit comme en saut
			return ["hurt", int(-fall_p * (int(anims["hurt"].frames) - 1))]
		return ["airborne", int(fall_p * (int(anims["airborne"].frames) - 1))]
	if cine == "enter":
		if anims.has("enter"):
			var a: Dictionary = anims["enter"]
			return ["enter", mini(int(cine_t * a.fps / 60.0), int(a.frames) - 1)]
		return _loop("walk", cine_t)
	if cine == "walk":
		return _loop("walk", anim_t) if state == ST.WALK else _loop("idle", anim)
	match state:
		ST.IDLE:
			if weapon == "bar" and hero_id == "wu" and anims.has("bar_swing"):
				return ["bar_swing", 0]                     # Bu : la barre empoignée à deux mains, en garde
			if weapon == "bar" and anims.has("bar_idle"):
				return _loop("bar_idle", anim)              # barre sur l'épaule, lames / fusil rangés
			return _loop("idle", anim)
		ST.WALK:
			if weapon == "bar" and anims.has("bar_walk"):
				return _loop("bar_walk", int(anim_t * (1.6 if running else 1.0)))
			return _loop("run" if running else "walk", anim_t)    # le cycle part du début à chaque départ
		ST.JUMP:
			if vault_t > VAULT_UP and vault_t <= VAULT_TOP:
				return _once("land", 0)
			return _jump_frame()
		ST.LAND:
			if dive_landed:
				var nh: int = anims["superair_hit"].frames
				return ["superair_hit", clampi(1 + int((1.0 - timer / 34.0) * (nh - 1)), 1, nh - 1)]
			if not land_seq.is_empty() and timer > 6:
				return land_seq[clampi(int(float(LAND_TAIL + 6 - timer) / LAND_TAIL * land_seq.size()), 0, land_seq.size() - 1)]
			return _once("land", maxi(0, anim_t - (0 if land_seq.is_empty() else LAND_TAIL)))
		ST.ATTACK:
			if move == null:
				return _loop("idle", anim)
			var m: Dictionary = move
			if m.name == "super_spin":
				if mframe <= m.startup:
					return _over("super_charge", float(mframe) / m.startup)
				if mframe > m.startup + m.active and anims.has("super_end"):
					return _over("super_end", clampf(float(mframe - m.startup - m.active) / m.recovery, 0.0, 1.0))
				return _loop("super_spin", mframe - m.startup - 1)     # la salve part de sa 1re image (1er coup de feu)
			if m.name == "super_dive":
				return _loop("superair_dive", mframe)
			var sq := _air_seq(m)
			if not sq.is_empty():
				var ph := 0 if mframe <= m.startup else 1 if mframe <= m.startup + m.active else 2
				var t0: int = [0, m.startup, m.startup + m.active][ph]
				var ln: int = [m.startup, 10 if m.spike else m.active, m.recovery][ph]
				return sq[ph][clampi(int(float(mframe - t0 - 1) / maxi(1, ln) * sq[ph].size()), 0, sq[ph].size() - 1)]
			# héros sans ses planches (banc) : doublure avec une animation proche de Nyssa
			var an: String = m.anim if anims.has(m.anim) else STAND_IN.get(m.anim, "atk1")
			var a: Dictionary = anims[an]
			var n: int = a.frames
			var p0: int = m.anim_phases[0]
			var p1: int = m.anim_phases[1]
			var i: int
			if mframe <= m.startup:
				i = int(float(mframe) / max(1, m.startup) * p0)
			elif mframe <= m.startup + m.active:
				# plongée : la pose de frappe se déroule vite puis tient jusqu'au sol
				var act: int = 10 if m.spike else m.active
				i = p0 + int(minf(1.0, float(mframe - m.startup) / act) * (p1 - p0))
			else:
				i = p1 + int(float(mframe - m.startup - m.active) / max(1, m.recovery) * (n - p1))
			return [an, clampi(i, 0, n - 1)]
		ST.HITSTUN:
			return _once("hurt", anim_t)
		ST.GRABBED:
			return _once("airborne", 12 + anim_t / 3)
		ST.AIRBORNE:
			return _once("airborne", anim_t)
		ST.KNOCKDOWN, ST.DEAD:
			return _once("knockdown", anim_t)
		ST.GETUP:
			return _over("getup", 1.0 - timer / 20.0)
		ST.TAUNT:
			if check_with != null:
				# check : le bras part vers le partenaire, tient au contact, puis revient
				var k := clampf(timer / 18.0, 0.0, 1.0) if timer < 30 else clampf((CHECK_LEN - timer) / 18.0, 0.0, 1.0)
				var cf: Array = CHECK_POSE.get(hero_id, ["taunt", 0, 8])
				if not anims.has(cf[0]):
					cf = ["taunt", 0, 8]
				return [cf[0], clampi(int(lerpf(cf[1], cf[2], k)), 0, int(anims[cf[0]].frames) - 1)]
			return _over("taunt", timer / 60.0)
		ST.DODGE:
			if hero_id == "wu":
				# Bu : roulade arrière au sol puis il se redresse d'un coup de reins (images 2 à 17 du relevé)
				var k := 1.0 - timer / 22.0
				return ["getup", clampi(2 + int(k * 16), 2, anims["getup"].frames - 1)]
			return _over("dodge", 1.0 - timer / 22.0)
		ST.GRAB:
			match grab_act:
				"snatch":
					# bras lancé vers lui (main tendue), puis ramené contre soi : il l'empoigne
					if timer < 5:
						return GRAB_REACH[hero_id] if GRAB_REACH.has(hero_id) else ["atk1", 1]
					return ["atk2", 1]
				"knee":
					return _over("atk2", timer / 16.0)
				"throw_f", "throw_b":
					return _over("finisher", timer / 26.0)
			# tenu au col contre soi ; quand il se débat, la prise vacille
			var fight := grab_idle > GRAB_FREE - 55 and (grab_idle / 5) % 2 == 0
			return ["atk2", 0 if fight else 1]
		ST.PICKUP:
			if grab_whiff:
				# bras lancé devant lui puis ramené : il attrape le vide
				if timer > 6:
					return GRAB_REACH[hero_id] if GRAB_REACH.has(hero_id) else ["atk1", 1]
				return ["atk2", 1]
			# se baisse, attrape l'objet, se relève (images d'accroupissement du relevé)
			var seq := [10, 9, 8, 8, 8, 8, 9, 10]
			if hero_id == "flic":
				# Kade-Cop : il plie les genoux comme à la réception d'un saut, attrape l'objet, se redresse
				var squat := [["land", 3], ["land", 6], ["land", 9], ["land", 9], ["land", 9], ["land", 6], ["land", 3]]
				return squat[clampi(int((1.0 - timer / 24.0) * squat.size()), 0, squat.size() - 1)]
			if hero_id == "wu":
				# Bu : il fléchit les jambes puis se penche, la main vers le sol, et se redresse
				var bend := [["launcher", 1], ["launcher", 0], ["scoop", 0], ["scoop", 0], ["scoop", 0], ["launcher", 0], ["launcher", 1]]
				return bend[clampi(int((1.0 - timer / 24.0) * bend.size()), 0, bend.size() - 1)]
			return ["getup", seq[clampi(int((1.0 - timer / 24.0) * seq.size()), 0, seq.size() - 1)]]
	return _loop("idle", anim)


## Durée de l'entrée de dos (images de jeu)
func cine_len() -> int:
	if anims.has("enter"):
		return int(anims["enter"].frames * 60.0 / anims["enter"].fps) - 10
	return 100


## Scène de la porte du repaire : il va se placer devant, puis se retourne et entre de dos
func _cine_tick() -> void:
	anim += 1
	cine_t += 1
	move = null
	if cine == "walk":
		var d := cine_to - Vector2(gx, gy)
		if d.length() < 2.5:
			gx = cine_to.x
			gy = cine_to.y
			state = ST.IDLE
			if cine_t > 20:
				cine = "enter"
				cine_t = 0
				facing = 1
			return
		cine_t = 0
		state = ST.WALK
		facing = 1 if d.x >= 0 else -1
		gx += clampf(d.x, -2.1, 2.1)
		gy += clampf(d.y, -1.5, 1.5)
	elif cine == "enter" and anims.has("enter"):
		# l'image rapetisse en s'éloignant : on la fait aussi remonter un peu vers le fond de la porte
		if cine_t > 40 and cine_t < 150:
			gy -= 0.16
	elif cine == "enter" and not anims.has("enter"):
		# pas d'animation de dos : il s'éloigne vers le fond et s'efface
		state = ST.WALK
		gy -= 0.5
		alpha = maxf(0.0, 1.0 - cine_t / 90.0)


func _draw() -> void:
	draw_shadow(vis_scale)
	var fr := current_frame()
	var a: Dictionary = anims[fr[0]]
	var w: float = a.w
	var h: float = a.h
	var shake_x := 0.0
	if hitstop > 0 and hit_flash > 0:
		# tremblement d'impact à la Streets of Rage 4 (gauche / droite), à la place du flash blanc
		shake_x = 3.0 if Engine.get_physics_frames() % 2 == 0 else -3.0
	# certaines vidéos sont cadrées plus large : 'scale' les ramène à la taille de l'attente
	var k: float = vis_scale * float(a.get("scale", 1.0))
	var tint := Color.WHITE
	if charge_t >= CHARGE_FULL:
		# coup chargé prêt : le héros tremble et s'entoure d'un léger halo rouge qui pulse
		shake_x = randf_range(-1.3, 1.3)
		var pulse := 0.75 + 0.25 * sin(charge_t * 0.35)
		draw_set_transform(Vector2(0, -roundf(gz) - body_h * 0.5), 0.0, Vector2(1.0, 1.9))
		for i in 7:
			draw_circle(Vector2.ZERO, body_w * (0.7 + i * 0.16), Color(1.0, 0.1, 0.08, 0.085 * pulse))
		draw_set_transform(Vector2.ZERO)
		tint = Color(1.0, 0.82, 0.8).lerp(Color.WHITE, 0.5 - 0.5 * pulse)
	if fr.size() > 2:
		# coup aérien incliné : le corps bascule autour des hanches
		var hp0 := Vector2(0, -44.0 * k)
		draw_set_transform_matrix(Transform2D(0.0, Vector2(shake_x, -roundf(gz)) + hp0) * Transform2D(float(fr[2]) * facing, Vector2.ZERO) * Transform2D(0.0, Vector2(facing * k, k), 0.0, -hp0))
	elif ultra_anim != "" and (ultra_rot != 0.0 or ultra_jet > 0.0):
		# vol de l'Ultra : le corps pivote autour des hanches, les flammes partent de la plante des pieds
		var hip := Vector2(0, -44.0 * k)
		var body := Transform2D(0.0, Vector2(shake_x, -roundf(gz)) + hip) * Transform2D(ultra_rot * facing, Vector2.ZERO) * Transform2D(0.0, Vector2(facing * k, k), 0.0, -hip)
		if ultra_jet > 0.0:
			for ft in JET_FEET.get(ultra_anim, JET_FEET["default"]):
				_draw_jet(body * ft, ultra_jet)
		draw_set_transform_matrix(body)
	else:
		draw_set_transform(Vector2(shake_x, -roundf(gz)), 0.0, Vector2(facing * k, k))
	StrikeTrail.draw(self, true)
	draw_frame(a, fr[1], w, h, tint)
	StrikeTrail.draw(self, false)
	draw_set_transform(Vector2.ZERO)
	_draw_weapon()
	if G.game != null and G.game.players.size() > 1:
		_draw_tag()
	draw_debug_boxes()


func solid() -> bool:
	return hero_id == "flic"


## Pendant un ULTRA tout est figé : le clignotement d'invincibilité resterait bloqué à moitié transparent
func steady() -> bool:
	return G.game != null and G.game.ultra_t > 0 or Entree.on()


## Flamme de propulsion sous une botte : trois couches qui vacillent, halo doux, pointe vers le sol
func _draw_jet(at: Vector2, f: float) -> void:
	for i in 4:
		draw_circle(at + Vector2(0, 8), (20.0 - i * 4.0) * f, Color(1.0, 0.45, 0.1, 0.07))
	var len := (34.0 + randf_range(-5.0, 7.0)) * f
	var lean := randf_range(-1.5, 1.5)
	for l in [[7.0, 1.0, Color(1.0, 0.33, 0.06, 0.9)], [4.8, 0.74, Color(1.0, 0.74, 0.16, 0.95)], [2.6, 0.48, Color(1.0, 0.98, 0.9)]]:
		var w: float = l[0] * (0.7 + 0.3 * f)
		var h: float = len * l[1]
		draw_colored_polygon(PackedVector2Array([at + Vector2(-w * 0.7, 0), at + Vector2(w * 0.7, 0), at + Vector2(w, h * 0.22),
			at + Vector2(w * 0.45 + lean * 0.5, h * 0.62), at + Vector2(lean, h), at + Vector2(-w * 0.45 + lean * 0.5, h * 0.62), at + Vector2(-w, h * 0.22)]), l[2])


## Coop : repère de couleur au-dessus de la tête (J1…J4) et anneau au sol
func _draw_tag() -> void:
	var c: Color = G.PLAYER_COLORS[pidx]
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(cos(a) * body_w * 0.95, sin(a) * 4.5 + 1))
	pts.append(pts[0])
	draw_polyline(pts, Color(c, 0.85), 1.5, true)
	var y := -body_h * 1.22 - roundf(gz) - 8.0
	var f := Txt.body()
	var s := Txt.t("J%d") % (pidx + 1)
	draw_colored_polygon(PackedVector2Array([Vector2(-11, y - 11), Vector2(11, y - 11), Vector2(11, y), Vector2(4, y), Vector2(0, y + 5),
		Vector2(-4, y), Vector2(-11, y)]), c)
	Txt.draw(self, f, Vector2(-12, y - 2), s, HORIZONTAL_ALIGNMENT_CENTER, 24, 10, Color("0b0816"))


# ------------------------------------------------------------------ coop : le check
## Un autre joueur debout tout près, sur la même ligne : L1 lance un check au lieu de la provocation
func _check_partner():
	if G.game == null:
		return null
	for p in G.game.players:
		if p == self or not is_instance_valid(p) or not p.visible or p.lives <= 0 or p.cine != "":
			continue
		if p.state not in [ST.IDLE, ST.WALK] and not (p.state == ST.TAUNT and p.check_with == null):
			continue
		var dx: float = absf(p.gx - gx)
		if dx < 100.0 and absf(p.gy - gy) < 16.0 and p.gz < 1.0 and gz < 1.0:
			return p
	return null


func _start_check(mate) -> void:
	check_with = mate
	state = ST.TAUNT
	timer = 0
	vx = 0.0
	held = null
	facing = 1 if mate.gx > gx else -1


func _check_tick() -> void:
	timer += 1
	var mate = check_with
	if not is_instance_valid(mate) or mate.check_with != self:
		check_with = null
		state = ST.IDLE
		return
	# ils se placent face à face, à bonne distance, et sur la même ligne
	if timer < 18:
		var want: float = CHECK_REACH.get(hero_id, 32.0) + CHECK_REACH.get(mate.hero_id, 32.0)
		var mid: float = (gx + mate.gx) * 0.5
		var side: float = -1.0 if gx < mate.gx else 1.0
		gx = lerpf(gx, mid + side * want * 0.5, 0.3)
		gy = lerpf(gy, (gy + mate.gy) * 0.5, 0.25)
		facing = 1 if mate.gx > gx else -1
	if timer == 20 and gx < mate.gx:
		# contact (une seule fois pour les deux) : étincelle, « CHECK ! », un peu de super pour chacun
		var cx: float = (gx + mate.gx) * 0.5
		G.game.fx_spark(cx, gy, 52, true)
		G.game.fx_text(cx, gy, 96, "CHECK !", G.C_ECLAT)
		G.shake = maxf(G.shake, 1.5)
		Audio.cue("melee", -4.0)
		# la voix du check : « Yeah ! » s'il y a une héroïne, « Ok buddy ! » entre deux héros
		Audio.cue("check_f" if hero_id in FEMALE_HEROES or mate.hero_id in FEMALE_HEROES else "check_m", 0.0, 0.02)
		for q in [self, mate]:
			q.meter = mini(G.METER_MAX, q.meter + G.METER_BAR / 4)
	if timer >= CHECK_LEN:
		check_with = null
		state = ST.IDLE


## Provocation seule : vulnérable, mais remplit une demi-barre de super
func _taunt_tick() -> void:
	# PROVOCATION : vulnérable, mais remplit une demi-barre de super
	timer += 1
	if timer == 10 and hero_id == "gravel":
		Audio.cue("reload", -2.0, 0.03)      # Walker réarme son fusil à pompe, une fois
	if timer == 36 and taunt_cd == 0:
		meter = mini(G.METER_MAX, meter + G.METER_BAR / 2)
		G.game.fx_text(gx, gy, 86, "+½ SUPER", G.C_LUEUR)
		taunt_cd = TAUNT_CD      # la fine jauge sous l'énergie se recharge avant la prochaine
	if timer >= 60: state = ST.IDLE


func move_hero() -> String:
	return hero_id
