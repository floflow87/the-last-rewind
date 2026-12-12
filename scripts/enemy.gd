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
	"boss":    {"base": "boss", "name": "MOIGNON - LE COLOSSE DE FERRAILLE", "hp": 480, "spd": 1.0, "cd": 0.65, "boss": true},
}
var is_boss := false
var variant := "grunt"
var display_name := "PILLARD"
var cd_mul := 1.0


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
	hp = vd.hp
	spd = vd.spd
	hold_dist *= vd.get("hold", 1.0)
	attack_cd = int(attack_cd * cd_mul)
	hp_max = hp
	vis_scale = G.CHAR_SCALE
	body_w *= vis_scale
	body_h *= vis_scale
	reach *= vis_scale


func _physics_process(_d: float) -> void:
	if G.game != null and G.game.ultra_frozen(self):
		queue_redraw()     # Ultra : figé jusqu'à l'onde finale
		return
	if puppet:
		_puppet_tick()
		return
	if hitstop > 0:
		hitstop -= 1
		sync_node()
		return
	common_tick()
	attack_cd = maxi(0, attack_cd - 1)
	var p: Fighter = null
	p = pick_player()

	match state:
		ST.IDLE, ST.WALK:
			if p == null or p.state == ST.DEAD:
				token_release()
				state = ST.IDLE
			else:
				facing = 1 if p.gx >= gx else -1
				if try_dodge(p):
					sync_node()
					return
				var side := -1 if gx < p.gx else 1
				var tx: float
				var ty: float
				if not has_token and attack_cd == 0 and absf(p.gx - gx) < 170:
					token_take()
				var attacked := false
				if has_token:
					tx = p.gx + side * reach
					ty = p.gy
					token_time += 1
					if absf(tx - gx) < 6 and absf(p.gy - gy) < 6 and p.gz < 20:
						move_start(atk_move)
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
			if mframe == move.startup + 1:
				# impact au sol du coup lourd : poussière + secousse, même dans le vide
				if kind == "brute":
					G.game.fx_dust(gx + facing * 30, gy)
					G.shake = max(G.shake, 2.0)
				else:
					vx = facing * 2.0   # petit pas en avant sur le coup
			if move_is_active():
				attack_check()
			if mframe >= move_total():
				move = null
				state = ST.IDLE
				token_release()
				attack_cd = int(randi_range(50, 110) * cd_mul)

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
			gy = clampf(gy + dodge_vy, G.FLOOR_TOP, G.FLOOR_BOTTOM)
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
			timer -= 1
			if timer <= 0:
				state = ST.GETUP
				timer = 22
				invuln = 26

		ST.GETUP:
			timer -= 1
			if timer <= 0:
				state = ST.IDLE
				attack_cd = maxi(attack_cd, 40)

		ST.DEAD:
			token_release()
			timer -= 1
			alpha = timer / 70.0
			if timer <= 0:
				G.game.kos += 1
				G.score += hp_max * 3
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


# ------------------------------------------------------------------ saisie
func grabbed_by(p) -> void:
	grabber = p
	state = ST.GRABBED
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
			G.score += m.dmg * 5
			G.shake = maxf(G.shake, m.shake)
			G.game.fx_spark(e.gx, e.gy + 1, e.gz + e.body_h * 0.6, true, e)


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


# ------------------------------------------------------------------ esquive (Patineuse)
func try_dodge(p: Fighter) -> bool:
	if kind != "skater" or dodge_cd > 0 or p.state != ST.ATTACK or p.move == null:
		return false
	if p.mframe > p.move.startup or absf(p.gx - gx) > 95 or absf(p.gy - gy) > G.DEPTH_TOL + 8 or p.gz > 30:
		return false
	if randf() > 0.6:
		dodge_cd = 14       # raté : elle ne retente pas sur ce même coup
		return false
	token_release()
	state = ST.DODGE
	timer = 20
	invuln = 16
	dodge_cd = 80
	vx = -facing * 6.0
	dodge_vy = (-1.0 if gy < p.gy else 1.0) * 1.4
	if gy + dodge_vy * 20 > G.FLOOR_BOTTOM or gy + dodge_vy * 20 < G.FLOOR_TOP:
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
		draw_string(ThemeDB.fallback_font, Vector2(-20, -gz - body_h - 16), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 18, G.C_DANGER)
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
	match state:
		ST.WALK:
			return _fr("walk", anim, true)
		ST.ATTACK:
			if move != null:
				var a: Dictionary = _anims[kind]["attack"]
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
				return ["attack", clampi(i, 0, n - 1)]
		ST.HITSTUN:
			return _fr("hurt", anim_t, false)
		ST.GRABBED:
			# tenu : plié par la prise ; il gigote de plus en plus avant de s'arracher
			var gi: int = grabber.grab_idle if grabber != null and is_instance_valid(grabber) and "grab_idle" in grabber else 0
			# dernières images de la douleur : sans l'étoile d'impact dessinée dans les premières
			var hn: int = _anims[kind]["hurt"].frames
			if gi > 70:
				return ["hurt", hn - 1 - (anim / 4) % 2]
			return ["hurt", hn - 1]
		ST.DODGE:
			return _fr("walk", anim * 2, true)
		ST.AIRBORNE:
			return _fr("airborne", anim_t, false)
		ST.KNOCKDOWN, ST.DEAD:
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
	var fr := _current_frame()
	var a: Dictionary = _anims[kind][fr[0]]
	var shake_x := hit_shake_x()
	# images rémanentes de l'esquive (teinte statique, de plus en plus transparentes)
	for i in ghosts.size():
		var gp: Vector2 = ghosts[i] - Vector2(gx, gy)
		draw_set_transform(gp + Vector2(0, -roundf(gz)), 0.0, Vector2(facing * vis_scale, vis_scale))
		draw_texture_rect_region(a.tex, Rect2(-a.origin[0], -a.origin[1], a.w, a.h), src_rect(a, fr[1]),
			Color(G.C_STATIQUE, 0.4 - i * 0.07))
	draw_set_transform(Vector2(shake_x, -roundf(gz)), 0.0, Vector2(facing * vis_scale, vis_scale))
	draw_texture_rect_region(a.tex, Rect2(-a.origin[0], -a.origin[1], a.w, a.h), src_rect(a, fr[1]))
	draw_set_transform(Vector2.ZERO)
	if state == ST.ATTACK and move != null and mframe <= move.startup and (mframe % 6) < 3:
		draw_string(ThemeDB.fallback_font, Vector2(-20, -gz - body_h - 16), "!", HORIZONTAL_ALIGNMENT_CENTER, 40, 18, G.C_DANGER)
	draw_debug_boxes()