class_name Boss
extends Enemy
## MOIGNON — chef des Rats de Ferraille (Lore : « un colosse à bras mécanique bricolé avec une grue de chantier »).
## Corps : animations du Colosse, agrandi à la taille boss de la bible DA (110 à 160 px).
## Bras-grue dessiné en code par-dessus : vérin hydraulique, flèche en treillis jaune chantier, pince à trois dents.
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
		_puff(Vector2(-10, -72))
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
			_puff(Vector2(-12, -70))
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


const SHOULDER := Vector2(-10, -66)
const L1 := 34.0
const L2 := 46.0


func _arm_pose() -> Array:
	# [épaule, angle vérin, angle flèche] en coordonnées du sprite (regard vers la droite)
	match state:
		ST.AIRBORNE:
			return [Vector2(-14, -44), -2.6, -2.9]
		ST.KNOCKDOWN, ST.DEAD:
			return [Vector2(-50, -14), PI - 0.05, PI + 0.1]
		ST.GETUP:
			var k := 1.0 - timer / 22.0
			return [Vector2(-50, -14).lerp(SHOULDER, k), lerpf(PI, a1, k), lerpf(PI + 0.1, a2, k)]
		ST.HITSTUN:
			return [SHOULDER + Vector2(-3, 1), a1 - 0.15, a2 - 0.2]
	var bob := Vector2.ZERO
	if state == ST.WALK:
		bob.y = -absf(cos(anim * 0.17)) * 1.5
	return [SHOULDER + bob, a1, a2]


func _tip_local() -> Vector2:
	var pose := _arm_pose()
	var e: Vector2 = pose[0] + Vector2.from_angle(pose[1]) * L1
	return e + Vector2.from_angle(pose[2]) * L2


func _beam(p0: Vector2, p1: Vector2, w: float, base: Color, dark: Color, light: Color) -> void:
	var d := (p1 - p0).normalized()
	var n := d.orthogonal() * (w * 0.5)
	var o := d.orthogonal() * (w * 0.5 + 1.2)
	draw_colored_polygon(PackedVector2Array([p0 + o - d * 1.2, p1 + o + d * 1.2, p1 - o + d * 1.2, p0 - o - d * 1.2]), C_OUT)
	draw_colored_polygon(PackedVector2Array([p0 + n, p1 + n, p1 - n, p0 - n]), base)
	# lumière en haut à gauche : bord éclairé / bord dans l'ombre
	var up := n if n.y < 0 else -n
	draw_line(p0 + up * 0.7, p1 + up * 0.7, light, 1.4)
	draw_line(p0 - up * 0.7, p1 - up * 0.7, dark, 1.4)


func _draw_arm() -> void:
	var pose := _arm_pose()
	var s: Vector2 = pose[0]
	var e: Vector2 = s + Vector2.from_angle(pose[1]) * L1
	var tip: Vector2 = e + Vector2.from_angle(pose[2]) * L2
	# harnais de cuir qui tient le bras sur le torse
	draw_line(s + Vector2(2, 2), Vector2(12, -36), C_OUT, 5.0)
	draw_line(s + Vector2(2, 2), Vector2(12, -36), Color("5a3424"), 3.0)
	# câble du treuil (épaule → pince), sous la flèche
	var grapple_out := act == "grapple" and hook_d > tip.x * vis_scale + 1.0
	var claw_pos := tip
	if grapple_out:
		claw_pos = Vector2(hook_d / vis_scale, tip.y)
	draw_line(s + Vector2(-4, -3), e + Vector2(0, -5), C_OUT, 1.6)
	draw_line(e + Vector2(0, -5), claw_pos, C_OUT, 1.6)
	# VÉRIN : corps jaune + tige d'acier
	var mid := s.lerp(e, 0.55)
	_beam(mid, e, 4.5, C_ST, C_STD, C_STL)
	_beam(s, mid, 9.0, C_Y, C_YD, C_YL)
	draw_line(s.lerp(mid, 0.2), s.lerp(mid, 0.85), C_RUST, 1.2)   # durite hydraulique
	# FLÈCHE EN TREILLIS
	_beam(e, tip, 10.0, C_Y, C_YD, C_YL)
	var d := (tip - e).normalized()
	var n := d.orthogonal() * 3.2
	var inner := PackedVector2Array([e + n + d * 3, tip + n - d * 9, tip - n - d * 9, e - n + d * 3])
	draw_colored_polygon(inner, Color("3a2018"))
	var steps := 6
	for i in steps:
		var a := e.lerp(tip - d * 9, float(i) / steps) + d * 3
		var b := e.lerp(tip - d * 9, float(i + 1) / steps) + d * 3
		draw_line(a + (n if i % 2 == 0 else -n), b + (-n if i % 2 == 0 else n), C_Y, 1.6)
	# bandes de danger au bout de la flèche
	for i in 3:
		var c0 := tip - d * (8.5 - i * 3.0)
		var q := PackedVector2Array([c0 + n * 1.5, c0 + n * 1.5 + d * 1.5, c0 - n * 1.5 + d * 3.0, c0 - n * 1.5 + d * 1.5])
		draw_colored_polygon(q, C_OUT)
	# articulations
	_bolt(e, 4.5)
	# lampe de chantier : clignote, rouge fixe en phase 2 ou pendant une préparation
	var lamp_on := phase2 or (act != "" and act != "dizzy") or (anim / 20) % 2 == 0
	var lp := e + Vector2(0, -6)
	if lamp_on:
		draw_circle(lp, 5.0, _red(0.25))
	draw_circle(lp, 2.4, C_OUT)
	draw_circle(lp, 1.6, G.C_DANGER if lamp_on else Color("5a1c1c"))
	# PINCE (sur la flèche, ou au bout du câble pendant le grappin)
	_draw_claw(claw_pos, pose[2] if not grapple_out else 0.0)
	# épaule : moyeu rouillé boulonné + tambour du treuil
	draw_circle(s, 10.0, C_OUT)
	draw_circle(s, 8.8, C_RUST)
	draw_circle(s + Vector2(-1.5, -1.5), 6.5, Color("8a4a2a"))
	draw_circle(s, 4.0, C_STD)
	draw_circle(s, 2.6, C_ST)
	for i in 4:
		var bp := s + Vector2.from_angle(i * TAU / 4 + 0.6) * 6.8
		draw_circle(bp, 1.1, G.C_ECLAT)


func _bolt(p: Vector2, r: float) -> void:
	draw_circle(p, r + 1.2, C_OUT)
	draw_circle(p, r, C_ST)
	draw_circle(p + Vector2(-0.8, -0.8), r * 0.45, C_STL)


func _draw_claw(p: Vector2, ang: float) -> void:
	var xf := Transform2D(ang, p)
	var o := claw_open * 0.6
	# paume : bloc jaune à bandes
	var palm := PackedVector2Array([Vector2(-3, -7), Vector2(7, -7), Vector2(7, 7), Vector2(-3, 7)])
	draw_colored_polygon(xf * PackedVector2Array([Vector2(-4.2, -8.2), Vector2(8.2, -8.2), Vector2(8.2, 8.2), Vector2(-4.2, 8.2)]), C_OUT)
	draw_colored_polygon(xf * palm, C_Y)
	draw_colored_polygon(xf * PackedVector2Array([Vector2(-3, -7), Vector2(7, -7), Vector2(7, -5), Vector2(-3, -5)]), C_YL)
	draw_colored_polygon(xf * PackedVector2Array([Vector2(0, -7), Vector2(3, -7), Vector2(-1, 7), Vector2(-3, 7)]), C_OUT)
	# trois dents d'acier recourbées
	for side: float in [-1.0, 0.0, 1.0]:
		var rot := side * (0.25 + o) if side != 0.0 else 0.0
		var ln := 15.0 if side != 0.0 else 11.0
		var base := Vector2(7, side * 4.5)
		var tx := Transform2D(ang, p) * Transform2D(rot, base)
		var prong := PackedVector2Array([Vector2(0, -2.4), Vector2(ln * 0.6, -2.6 + side * -1.0), Vector2(ln, -side * 2.5 - 0.2),
			Vector2(ln * 0.65, side * 0.6 + 0.8), Vector2(0, 2.4)])
		var outl := PackedVector2Array()
		for v in prong:
			outl.append(v * 1.15 + Vector2(-0.6, 0))
		draw_colored_polygon(tx * outl, C_OUT)
		draw_colored_polygon(tx * prong, C_ST)
		draw_line(tx * Vector2(1, -1.4), tx * Vector2(ln * 0.6, -1.6 + side * -1.0), C_STL, 1.0)
	_bolt(xf * Vector2(1.5, 0), 2.2)


# ------------------------------------------------------------------ vapeur
func _puff(at: Vector2) -> void:
	steam.append([at.x + randf_range(-2, 2), at.y, 0])


func _steam_tick() -> void:
	if phase2 and anim % 14 == 0:
		_puff(SHOULDER + Vector2(-6, -6))
	for s in steam:
		s[2] += 1
		s[1] -= 0.45
		s[0] -= 0.15
	steam = steam.filter(func(s): return s[2] < 40)


# ------------------------------------------------------------------ images du corps
func _current_frame() -> Array:
	var at: Dictionary = _anims[kind]["attack"]
	var n: int = at.frames
	var p0: int = at.phases[0]
	var p1: int = at.phases[1]
	match act:
		"slam", "swat":
			var su := (32 if phase2 else 42) if act == "slam" else (8 if hook_hit else 20)
			var i: int
			if t <= su:
				i = int(float(t) / su * p0)
			elif t <= su + 5:
				i = p0 + int(float(t - su) / 5.0 * (p1 - p0))
			else:
				i = p1 + int(float(t - su - 5) / 40.0 * (n - p1))
			return ["attack", clampi(i, 0, n - 1)]
		"roar":
			return ["attack", clampi(int(p0 * 0.8), 0, n - 1)]
		"charge":
			if t > (34 if phase2 else 46):
				return _fr("walk", anim * 3, true)
			return _fr("idle", anim, true)
		"grapple":
			return _fr("idle", anim, true)
		"dizzy":
			return ["hurt", 2]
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
	var xf := Transform2D(0.0, Vector2(sx, -roundf(gz))) * Transform2D(lean * facing, Vector2.ZERO) * Transform2D(0.0, Vector2(facing * vis_scale, vis_scale), 0.0, Vector2.ZERO)
	draw_set_transform_matrix(xf)
	var armor_tint := Color(1, 0.82, 0.78) if armor_t > 0 and anim % 8 < 4 else Color.WHITE
	draw_texture_rect_region(a.tex, Rect2(-a.origin[0], -a.origin[1], a.w, a.h), src_rect(a, fr[1]), armor_tint)
	_draw_arm()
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
