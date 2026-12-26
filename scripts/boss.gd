class_name Boss
extends Enemy
## MOIGNON - chef des Rats de Ferraille (Lore : « un colosse à bras mécanique bricolé avec une grue de chantier »).
## Corps : 5 vidéos Higgsfield (attente/marche, revers/rugissement, coup de grue, charge/grappin, touché/chute/relevé)
## détourées en planches (assets/characters/enemies/boss, voir tools/boss_cfg.json). Le bras-grue fait partie du corps ;
## seul le câble du grappin lancé loin est tracé par le jeu, avec la pince découpée dans la vidéo.
##
## PATTERN
##  Phase 1 (vie > 50 %) :
##   - REVERS DE GRUE  : de près, balayage du bras qui projette.
##   - COUP DE GRUE    : (son coup signature) le bras monte au-dessus de la tête, une cible rouge marque le sol,
##                       puis il écrase la zone (onde de choc). Le bras reste planté : fenêtre de punition.
##   - LA CHARGE       : il s'aligne sur la joueuse, une bande rouge annonce la trajectoire, puis il fonce
##                       bras en bélier jusqu'au bord de l'arène. Il s'y écrase et reste sonné.
##  Phase 2 (vie ≤ 50 %) : rugissement, lampe rouge allumée, vapeur, tout va plus vite, et :
##   - le coup de grue lance une seconde onde plus loin ;
##   - la charge repart dans l'autre sens (aller-retour) ;
##   - GRAPPIN : la pince part au bout du câble, attrape la joueuse, la ramène et enchaîne un revers.
##  Super-armure pendant ses préparations : on ne l'interrompt pas, il faut esquiver puis punir.

const BOSS_SCALE := 1.7
const TIP := Vector2(44, -93)     # bout de la flèche dans la vidéo (départ du câble), en pixels de jeu

# couleurs du bras (palette DA : braise / lueur pour la peinture chantier, rouge = danger)
const C_OUT := Color("24130f")
const C_Y := Color("e8a93a")
const C_YL := Color("ffd166")
const C_YD := Color("9c5a22")
const C_ST := Color("8e96a3")
const C_STL := Color("c9d1da")
const C_STD := Color("4a4f5c")
const C_RUST := Color("6e3420")

var act := ""           # action en cours ("" = déplacement)
var t := 0              # image dans l'action
var cool := 90          # délai avant la prochaine décision
var intent := ""        # action visée pendant qu'il se place
var phase2 := false
var intro_done := false
var charges_left := 0
var hook_d := 0.0       # distance de la pince (grappin), en pixels de jeu
var hooked: Fighter = null
var hook_hit := false
var poise := 0          # coups encaissés d'affilée : trop, et il passe en armure
var armor_t := 0
var a1 := 1.3           # angle du vérin (épaule → coude)
var a2 := 0.15          # angle de la flèche (coude → pince)
var claw_open := 0.3
var steam: Array = []   # [x, y, âge] en coordonnées locales
var claw_tex: Texture2D  # pince du grappin (découpée dans la vidéo), 2x plus fine que la taille logique
var tele: Node2D        # calque des avertissements au sol (sans le shader de recoloration du corps)

var m_slam: Dictionary
var m_ring: Dictionary
var m_swat: Dictionary
var m_charge: Dictionary
var m_hook: Dictionary
var m_roar: Dictionary


func setup(vk: String) -> void:
	super(vk)
	var f := BOSS_SCALE / vis_scale
	body_w *= f
	body_h *= f
	reach *= f
	vis_scale = BOSS_SCALE
	claw_tex = G.load_texture(BASE + "boss/boss_claw.png")
	tele = Node2D.new()
	tele.show_behind_parent = true
	tele.draw.connect(func(): _draw_telegraphs(tele))
	add_child(tele)
	m_slam = Moves.mv(42, 5, 46, 22, {"hb": [14, 78, -6, 44], "depth_bonus": 10, "launch_vz": 6.5, "launch_vx": 3.0,
		"hitstop": 12, "shake": 9.0, "meter": 0})
	m_ring = Moves.mv(0, 4, 0, 10, {"hb": [70, 118, -6, 14], "depth_bonus": 26, "launch_vz": 4.5, "launch_vx": 3.5,
		"hitstop": 6, "shake": 4.0, "meter": 0})
	m_swat = Moves.mv(20, 6, 28, 16, {"hb": [0, 62, 8, 70], "launch_vz": 5.5, "launch_vx": 5.5,
		"hitstop": 10, "shake": 5.0, "meter": 0})
	m_charge = Moves.mv(46, 999, 0, 16, {"hb": [-4, 48, 0, 72], "depth_bonus": 4, "launch_vz": 5.0, "launch_vx": 6.5,
		"hitstop": 9, "shake": 6.0, "meter": 0})
	m_hook = Moves.mv(26, 30, 20, 6, {"hitstun": 70, "kb": 0.0, "hitstop": 6, "shake": 3.0, "meter": 0})
	m_roar = Moves.mv(0, 1, 0, 0, {"hb": [-90, 90, -10, 120], "both_sides": true, "depth_bonus": 60,
		"launch_vz": 3.5, "launch_vx": 4.5, "hitstop": 4, "meter": 0})


# ------------------------------------------------------------------ boucle
func _physics_process(d: float) -> void:
	if G.game != null and G.game.ultra_frozen(self):
		queue_redraw()
		return
	if Entree.on():
		anim += 1          # un boss se dévoile : personne ne bouge
		sync_node()
		return
	if puppet:
		super(d)
		return
	if act == "" and state not in [ST.IDLE, ST.WALK]:
		super(d)     # sonné, projeté, au sol, relevé, KO : comportement commun
		return
	if hitstop > 0:
		hitstop -= 1
		sync_node()
		return
	common_tick()
	armor_t = maxi(0, armor_t - 1)
	_steam_tick()
	var p := _player()
	if act != "":
		_act_tick(p)
	else:
		_think(p)
	if entering:
		if gx > G.arena_l + 40 and gx < G.arena_r - 40:
			entering = false
	else:
		gx = clampf(gx, G.arena_l + 20, G.arena_r - 20)
	sync_node()


func _player() -> Fighter:
	return pick_player()


func _start(a: String) -> void:
	act = a
	t = 0
	state = ST.ATTACK
	hit_list = []
	vx = 0.0
	match a:
		"slam": move = m_slam
		"swat": move = m_swat
		"charge": move = m_charge
		"grapple": move = m_hook
		_: move = m_roar


func _end(next_cool: int) -> void:
	act = ""
	move = null
	state = ST.IDLE
	intent = ""
	cool = int(next_cool * (0.65 if phase2 else 1.0))


# ------------------------------------------------------------------ décisions
func _think(p: Fighter) -> void:
	cool = maxi(0, cool - 1)
	_arm_to(1.3 + 0.05 * sin(anim * 0.06), 0.15 + 0.06 * sin(anim * 0.05), 0.12)
	claw_open = 0.25 + 0.1 * sin(anim * 0.08)
	if p == null:
		state = ST.IDLE
		return
	if not entering and not intro_done:
		intro_done = true
		_start("roar")
		return
	if not phase2 and hp <= hp_max / 2:
		phase2 = true
		_start("roar")
		return
	facing = 1 if p.gx >= gx else -1
	var dx := absf(p.gx - gx)
	var dy := absf(p.gy - gy)
	if armor_t > 0 and dx < 110 and dy < 24:
		_start("slam")      # trop de coups encaissés : il riposte sans attendre
		return
	if intent == "" and cool == 0:
		var r := randf()
		if dx < 95:
			intent = "swat" if r < 0.55 else "slam"
		elif phase2 and dx < 230 and r < 0.4:
			intent = "grapple"
		elif dx > 140 and r < 0.6:
			intent = "charge"
		else:
			intent = "slam"
	# placement selon l'intention
	var tx := p.gx
	var ty := p.gy
	var go := false
	match intent:
		"swat":
			tx = p.gx - facing * 70
			go = dx < 100 and dy < 10
		"slam":
			tx = p.gx - facing * 100
			go = absf(dx - 100) < 22 and dy < 10
		"charge":
			tx = gx     # il garde sa distance, s'aligne seulement en profondeur
			if dx < 140:
				tx = p.gx - facing * 160
			go = dy < 6 and dx >= 120
		"grapple":
			tx = gx
			if dx < 120:
				tx = p.gx - facing * 150
			go = dy < 6 and dx >= 100
		_:
			tx = p.gx - facing * 130
			ty = p.gy + (30 if gy > p.gy else -30)
	if go:
		charges_left = 1 if phase2 else 0
		_start(intent)
		return
	var sp := spd * (1.3 if phase2 else 1.0)
	var mx := clampf(tx - gx, -sp, sp)
	var my := clampf(ty - gy, -sp * 0.8, sp * 0.8)
	if absf(tx - gx) < 3: mx = 0.0
	if absf(ty - gy) < 2: my = 0.0
	gx += mx
	gy += my
	state = ST.WALK if (mx != 0 or my != 0) else ST.IDLE
	if state == ST.WALK:
		_arm_to(1.2 + 0.14 * sin(anim * 0.17), 0.28 + 0.1 * sin(anim * 0.17 + 1.0), 0.2)


# ------------------------------------------------------------------ actions
func _act_tick(p: Fighter) -> void:
	t += 1
	match act:
		"roar": _tick_roar(p)
		"slam": _tick_slam()
		"swat": _tick_swat()
		"charge": _tick_charge()
		"grapple": _tick_grapple(p)
		"dizzy": _tick_dizzy()


func _tick_roar(p: Fighter) -> void:
	invuln = 4
	_arm_to(-1.55 + 0.12 * sin(t * 0.9), -1.35 + 0.15 * sin(t * 0.7), 0.25)
	claw_open = 0.7 + 0.3 * sin(t * 0.6)
	if t == 14:
		G.shake = max(G.shake, 7.0)
		G.game.fx_wave(gx, gy)
		G.game.fx_text(gx, gy, body_h + 20, "MOIGNON S'ÉNERVE !" if phase2 else "MOIGNON !", G.C_DANGER)
		if phase2 and p != null:
			hit_list = []
			attack_check(m_roar)   # le souffle repousse la joueuse
	if t % 10 == 0:
		_puff(Vector2(-60, -130))
	if t >= 70:
		_end(30)


func _tick_slam() -> void:
	var su := 32 if phase2 else 42
	if t <= su:
		# le bras monte au-dessus de la tête, la pince grande ouverte
		var k := _ease(float(t) / su)
		_arm_to(lerpf(1.2, -2.0, k), lerpf(0.2, -2.65, k), 0.35)
		claw_open = 0.9
		if t > su - 8:
			a1 += sin(t * 2.7) * 0.03   # vibration avant l'impact
	elif t <= su + 4:
		_arm_to(0.15, 1.15, 0.7)        # écrasement
		claw_open = 0.2
		if t == su + 2:
			var ix := gx + facing * 72.0
			G.game.fx_wave(ix, gy)
			G.game.fx_dust(ix - 16, gy)
			G.game.fx_dust(ix + 16, gy)
			G.game.fx_spark(ix, gy + 1, 6, true)
			G.shake = max(G.shake, 9.0)
			hit_list = []
			attack_check(m_slam)
	elif t <= su + 30:
		_arm_to(0.15, 1.15, 0.5)        # bras planté dans le sol : on peut le punir
		if phase2 and t == su + 14:
			G.game.fx_wave(gx + facing * 150.0, gy)
			G.shake = max(G.shake, 4.0)
			hit_list = []
			attack_check(m_ring)
	else:
		_arm_to(1.3, 0.15, 0.12)
		if t >= su + 52:
			_end(70)


func _tick_swat() -> void:
	var su := 8 if hook_hit else 20
	if t <= su:
		var k := _ease(float(t) / su)
		_arm_to(lerpf(1.2, -1.35, k), lerpf(0.2, -2.3, k), 0.4)
		claw_open = 0.2
	elif t <= su + 6:
		var k := float(t - su) / 6.0
		_arm_to(lerpf(-0.7, 0.55, k), lerpf(-0.4, 0.45, k), 0.8)
		if t == su + 1:
			hit_list = []
		attack_check(m_swat)
	else:
		_arm_to(1.3, 0.15, 0.12)
		if t >= su + 34:
			hook_hit = false
			_end(60)


func _tick_charge() -> void:
	var su := 34 if phase2 else 46
	if t <= su:
		# préparation : bras en bélier, il gratte le sol, vapeur
		_arm_to(0.55, 0.0, 0.25)
		claw_open = 0.1
		if t % 8 == 0:
			G.game.fx_dust(gx - facing * 14, gy)
			_puff(Vector2(-60, -128))
		if t == su:
			hit_list = []
			G.shake = max(G.shake, 3.0)
		return
	# course
	_arm_to(0.55 + 0.05 * sin(t * 0.8), 0.0, 0.4)
	gx += facing * (8.6 if phase2 else 7.4)
	if t % 4 == 0:
		G.game.fx_dust(gx - facing * 20, gy)
	attack_check(m_charge)
	var wall := gx >= G.arena_r - 36 if facing > 0 else gx <= G.arena_l + 36
	if wall:
		# il s'écrase contre le bord de l'arène
		gx = clampf(gx, G.arena_l + 36, G.arena_r - 36)
		G.shake = max(G.shake, 8.0)
		G.game.fx_spark(gx + facing * 30, gy, 60, true)
		G.game.fx_dust(gx + facing * 20, gy)
		if charges_left > 0:
			charges_left -= 1
			facing = -facing
			t = su - 20     # courte préparation, puis retour
			hit_list = []
		else:
			act = "dizzy"
			t = 0
			state = ST.IDLE
			move = null


func _tick_dizzy() -> void:
	_arm_to(1.45, 1.1, 0.1)
	claw_open = 0.6
	if t >= (55 if phase2 else 75):
		_end(40)


func _tick_grapple(p: Fighter) -> void:
	var su := 26
	if t <= su:
		_arm_to(0.95, -0.55, 0.3)
		claw_open = 0.8
		hook_d = 0.0
		hooked = null
		return
	var tip := _tip_local()
	var base_d := tip.x * vis_scale
	if hooked == null and t < 1000:
		_arm_to(0.6, 0.1, 0.5)
		hook_d = minf(hook_d + 11.0, 240.0) if hook_d >= base_d else base_d
		# la pince touche-t-elle la joueuse ?
		if p != null and p.invuln == 0 and p.state != ST.DEAD and p.gz < 50 and absf(p.gy - gy) < G.DEPTH_TOL + 4:
			var hx := gx + facing * hook_d
			if absf(p.gx - hx) < 16:
				hit_list = []
				p.take_hit(self, m_hook)
				hooked = p
				G.shake = max(G.shake, 3.0)
				G.game.fx_spark(p.gx, p.gy + 1, 40, false)
		if hook_d >= 240.0:
			t = 1000          # raté : il rembobine
	else:
		hook_d = maxf(base_d, hook_d - 8.0)
		claw_open = 0.0
		if hooked != null:
			if hooked.state != ST.HITSTUN:
				hooked = null      # elle s'est dégagée (roulade)
			else:
				hooked.gx = gx + facing * maxf(hook_d, 52.0)
				hooked.gy = gy
				hooked.vx = 0.0
				hooked.stun = maxi(hooked.stun, 8)
		if hook_d <= base_d + 1.0:
			var got := hooked != null
			hooked = null
			hook_d = 0.0
			if got:
				hook_hit = true
				_start("swat")
			elif t >= 1020:
				_end(50)


# ------------------------------------------------------------------ dégâts : super-armure
func _armored() -> bool:
	if armor_t > 0:
		return true
	match act:
		"roar", "charge":
			return true
		"slam":
			return t <= (32 if phase2 else 42) + 4
		"grapple":
			return t <= 26
	return false


func take_hit(att: Fighter, m: Dictionary) -> void:
	if _armored():
		var dmg: int = m.dmg
		if not m.get("super_hit", false):
			dmg = maxi(1, roundi(dmg * maxf(0.35, 1.0 - G.combo * 0.02)))
		hp -= dmg
		if hp > 0:
			hitstop = mini(m.hitstop, 6)
			hit_flash = 8
			on_hurt()
			return
	if hooked != null:
		hooked = null
	act = ""
	hook_hit = false
	intent = ""
	if state == ST.HITSTUN or state == ST.AIRBORNE:
		poise += 1
	else:
		poise = 1
	if poise >= (6 if phase2 else 8):
		poise = 0
		armor_t = 150    # il serre les dents : les prochains coups ne l'arrêtent plus
	super(att, m)
	cool = maxi(cool, 20)


# ------------------------------------------------------------------ bras-grue
func _arm_to(b1: float, b2: float, k: float) -> void:
	a1 = lerpf(a1, b1, k)
	a2 = lerpf(a2, b2, k)




func _tip_local() -> Vector2:
	return TIP / vis_scale


## Grappin lancé au-delà de la portée du bras : câble tendu + pince de la vidéo au bout.
func _draw_cable() -> void:
	if act != "grapple" or hook_d <= TIP.x + 1.0:
		return
	var a := TIP
	var b := Vector2(hook_d, TIP.y)
	draw_line(a, b, C_OUT, 3.0)
	draw_line(a + Vector2(0, -0.5), b + Vector2(0, -0.5), C_STD, 1.6)
	draw_line(a + Vector2(0, -1), b + Vector2(0, -1), C_STL, 0.6)
	var cs := claw_tex.get_size() * 0.5
	draw_texture_rect(claw_tex, Rect2(b + Vector2(-4, -cs.y * 0.5), cs), false)


# ------------------------------------------------------------------ vapeur
func _puff(at: Vector2) -> void:
	steam.append([at.x + randf_range(-2, 2), at.y, 0])


func _steam_tick() -> void:
	if phase2 and anim % 14 == 0:
		_puff(Vector2(-66, -136))
	for s in steam:
		s[2] += 1
		s[1] -= 0.45
		s[0] -= 0.15
	steam = steam.filter(func(s): return s[2] < 40)


# ------------------------------------------------------------------ images du corps
func _current_frame() -> Array:
	match act:
		"slam":
			# 0-30 bras levé, 31-34 impact, 34-55 pince plantée, 56-69 retour en garde
			var su := 32 if phase2 else 42
			var i: int
			if t <= su:
				i = int(float(t) / su * 31)
			elif t <= su + 4:
				i = 31 + int(float(t - su) / 4.0 * 3)
			elif t <= su + 30:
				i = 34 + int(float(t - su - 4) / 26.0 * 21)
			else:
				i = 56 + int(float(t - su - 30) / 22.0 * 13)
			return ["slam", clampi(i, 0, 69)]
		"swat":
			var su := 8 if hook_hit else 20
			var i: int
			if t <= su:
				i = int(float(t) / su * 17)
			elif t <= su + 6:
				i = 17 + int(float(t - su) / 6.0 * 5)
			else:
				i = 22 + int(float(t - su - 6) / 28.0 * 22)
			return ["swat", clampi(i, 0, 44)]
		"roar":
			return ["roar", clampi(int(t * 34.0 / 70.0), 0, 33)]
		"charge":
			var su := 34 if phase2 else 46
			if t > su:
				return _fr("run", anim, true)
			return ["charge", clampi(int(float(t) / su * 15), 0, 15)]
		"grapple":
			if t <= 26:
				return ["hook", clampi(int(t / 26.0 * 11), 0, 11)]
			if hook_d > TIP.x + 1.0:
				return ["hook_out", (anim / 4) % 5]
			return _fr("hook_back", anim_t, false)
		"dizzy":
			return _fr("idle", anim / 2, true)    # sonné : debout, l'attente ralentie (les étoiles tournent au-dessus)
	return super()


# ------------------------------------------------------------------ dessin
func _draw() -> void:
	if state != _prev_state:
		anim_t = 0
		_prev_state = state
	else:
		anim_t += 1
	tele.queue_redraw()
	draw_shadow(1.3 * vis_scale)
	var fr := _current_frame()
	var a: Dictionary = _anims[kind][fr[0]]
	var sx := hit_shake_x()
	# la charge penche le corps vers l'avant
	var lean := 0.0
	if act == "charge":
		lean = 0.12 if t > (34 if phase2 else 46) else 0.06
	var xf := Transform2D(0.0, Vector2(sx, -roundf(gz))) * Transform2D(lean * facing, Vector2.ZERO) * Transform2D(0.0, Vector2(facing, 1.0), 0.0, Vector2.ZERO)
	draw_set_transform_matrix(xf)
	var armor_tint := Color(1, 0.82, 0.78) if armor_t > 0 and anim % 8 < 4 else Color.WHITE
	draw_frame(a, fr[1], a.w, a.h, armor_tint)
	_draw_cable()
	for s in steam:
		var k: float = s[2] / 40.0
		draw_circle(Vector2(s[0], s[1]), 3.0 + k * 6.0, Color(0.85, 0.85, 0.9, 0.35 * (1.0 - k)))
	draw_set_transform(Vector2.ZERO)
	if act == "dizzy":
		for i in 3:
			var an := anim * 0.12 + i * TAU / 3
			var sp := Vector2(cos(an) * 16, -body_h - 8 + sin(an) * 4)
			draw_string(ThemeDB.fallback_font, sp + Vector2(-4, 4), "*", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, G.C_LUEUR)
	draw_debug_boxes()


func _draw_telegraphs(cv: CanvasItem) -> void:
	var blink := 0.5 + 0.5 * sin(anim * 0.6)
	match act:
		"slam":
			var su := 32 if phase2 else 42
			if t <= su + 2:
				# cible au sol de l'écrasement : se remplit pendant que le bras monte
				var k := clampf(float(t) / su, 0.0, 1.0)
				var cx := facing * 72.0
				cv_ellipse(cv, Vector2(cx, 0), 48, 10, _red(0.3 + 0.15 * blink), true)
				cv_ellipse(cv, Vector2(cx, 0), 48 * k, 10 * k, _red(0.55), true)
				cv_ellipse(cv, Vector2(cx, 0), 48, 10, _red(0.7 + 0.3 * blink), false)
				if phase2:
					cv_ellipse(cv, Vector2(facing * 150.0, 0), 36, 8, _red(0.25 + 0.15 * blink), true)
					cv_ellipse(cv, Vector2(facing * 150.0, 0), 36, 8, _red(0.6 + 0.3 * blink), false)
		"charge":
			if t <= (34 if phase2 else 46):
				# couloir de charge jusqu'au bord de l'arène, flèches qui défilent
				var edge := (G.arena_r - 36 - gx) if facing > 0 else (G.arena_l + 36 - gx)
				var x0 := minf(0.0, edge)
				cv.draw_rect(Rect2(x0, -10, absf(edge), 20), _red(0.28 + 0.14 * blink))
				cv.draw_line(Vector2(x0, -10), Vector2(x0 + absf(edge), -10), _red(0.8), 1.5)
				cv.draw_line(Vector2(x0, 10), Vector2(x0 + absf(edge), 10), _red(0.8), 1.5)
				var x := fmod(anim * 3.0, 30.0) + 20.0
				while x < absf(edge) - 6:
					var c := facing * x
					var tri := PackedVector2Array([Vector2(c - facing * 6, -7), Vector2(c + facing * 6, 0), Vector2(c - facing * 6, 7), Vector2(c - facing * 1, 0)])
					var sh := PackedVector2Array()
					for v in tri:
						sh.append(Vector2(c, 0) + (v - Vector2(c, 0)) * 1.35)
					cv.draw_colored_polygon(sh, Color(C_OUT, 0.7))
					cv.draw_colored_polygon(tri, _red(0.95))
					x += 30.0
		"grapple":
			if t <= 26:
				# ligne de visée du grappin
				var y := -roundf(gz) - 66.0
				var x := 40.0
				while x < 240.0:
					cv.draw_line(Vector2(facing * x, y), Vector2(facing * (x + 8), y), _red(0.6 + 0.4 * blink), 2.0)
					x += 14.0
				cv.draw_rect(Rect2(minf(facing * 40.0, facing * 240.0), -8, 200, 16), _red(0.22 + 0.12 * blink))


func cv_ellipse(cv: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, filled: bool) -> void:
	if rx < 1.0:
		return
	var pts := PackedVector2Array()
	for i in 25:
		var an := TAU * i / 24.0
		pts.append(c + Vector2(cos(an) * rx, sin(an) * ry))
	if filled:
		cv.draw_colored_polygon(pts, col)
	else:
		cv.draw_polyline(pts, Color(C_OUT, col.a * 0.7), 4.0)
		cv.draw_polyline(pts, col, 2.0)


func _red(a: float) -> Color:
	return Color(0.878, 0.227, 0.227, clampf(a, 0.0, 1.0))
