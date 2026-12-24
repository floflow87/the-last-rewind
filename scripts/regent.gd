class_name Regent
extends Node2D
## LA RÉGENTE, boss de la Cité Kairos : trois jauges de vie, et de nouvelles attaques à chaque jauge.
## Son ÉCHO rejoue chacun de ses coups, au même endroit, un instant plus tard.
## 1. LA LAME : ruées, toupie, vague d'échos dans deux couloirs sur trois.
## 2. LE TEMPS : temps arrêté (seules les bulles protègent), cadran géant dont l'aiguille se saute, bond, trois reflets dont un seul est vrai.
## 3. LE PENDULE : le balancier traverse la salle ; frappes éclair, pluie d'échos, cadran à deux aiguilles, triple bond ;
##    trois relais sortent du sol : tant qu'il en reste un, elle REMBOBINE sa mort (une fois).
## Tout est annoncé avant de frapper.
## Ce nœud (enfant du monde) dessine ce qui passe devant ; ses enfants dessinent l'écho, le sol et le balancier.

const GREEN := Color(0.45, 1.0, 0.45)
const GOLD := Color(1.0, 0.82, 0.3)
const ECHO := 46                 # images de retard de l'écho
const HIST := 200
const BUB := Vector2(46.0, 17.0)
const WARN := 104                # arrêt du temps : le temps de gagner une bulle
const STOP := 96                 # durée de l'arrêt
const ROD := 350.0               # longueur du balancier
const SWING := 0.86              # amplitude (radians)

static var cur: Regent = null
var e: Enemy
var t := 0
var act := 1
var hist: Array = []             # {fr, x, y, z, f, on, hb}
var echo_hits := {}
var echo_n: Node2D
var ground: Node2D
var pend: Node2D
var pend_tex: Texture2D
var pend_t := -1
var pend_lane := 0.0
var pend_goal := 0.0
var pend_cd := {}
var pend_side := 0
var bubbles: Array = []
var stop_t := 0                  # temps arrêté : images restantes
var frozen: Array = []
var relays: Array = []
var rewound := false
var rew_from := 0
var rew_hp := 0
var gold_t := 0                  # reflet blanc au moment où le temps s'arrête ou repart
var stop_gap := 260
var said := false
var waves: Array = []            # échos détachés : {n, kind ("run"/"drop"), x, y, z, f, t, wait, hits}
var dial := -1                   # cadran : images écoulées
var dial_c := Vector2.ZERO
var dial_cd := {}
var bag: Array = []              # attaques pas encore sorties : chacune passe avant qu'une autre revienne
var slash_at := Vector2.ZERO

## Ce qu'elle sait faire à chaque jauge
const POOLS := [
	["r_charge", "r_spin", "r_vague"],
	["r_cadran", "r_leap", "r_reflets", "r_stop"],
	["r_eclair", "r_pluie", "r_cadran", "r_leap", "r_eclair"]]
const LINES := {"r_charge": "TROP LENT !", "r_spin": "EN ARRIÈRE !", "r_leap": "À GENOUX !", "r_stop": "TEMPS, ARRÊTE-TOI !", "r_vague": "MES ÉCHOS, CHARGEZ !",
	"r_cadran": "TON HEURE A SONNÉ !", "r_reflets": "LAQUELLE EST LA VRAIE ?", "r_eclair": "PARTOUT À LA FOIS !", "r_pluie": "QU'IL PLEUVE DES LAMES !"}
const NAMES := ["LA LAME", "LE TEMPS", "LE PENDULE"]


static func attach(who: Enemy) -> Regent:
	var r := Regent.new()
	r.e = who
	cur = r
	r.z_index = 3
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	G.game.world.add_child(r)
	r.pend_tex = G.load_texture("res://assets/levels/kairos/balancier.png")
	r.echo_n = Node2D.new()
	r.echo_n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.echo_n.draw.connect(r._draw_echo)
	G.game.world.add_child(r.echo_n)
	r.pend = Node2D.new()
	r.pend.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.pend.draw.connect(r._draw_pend)
	G.game.world.add_child(r.pend)
	r.ground = Node2D.new()
	r.ground.draw.connect(r._draw_ground)
	G.game.ground_fx.add_child(r.ground)
	return r


func _exit_tree() -> void:
	for n in [echo_n, pend, ground] + waves.map(func(w): return w.n):
		if is_instance_valid(n):
			n.queue_free()


func _heroes() -> Array:
	return G.game.players.filter(func(p): return is_instance_valid(p) and p.lives > 0 and p.state != G.ST.DEAD)


func _say(s: String, c := GOLD, big := false) -> void:
	G.game.fx_text(e.gx, e.gy - 4, 84, s, c, big)


## Frappe avec une zone relative à (x, y, z, f), au nom de la Régente
func _strike(x: float, y: float, z: float, f: int, mv: String, hb, hits: Dictionary) -> void:
	var s := [e.gx, e.gy, e.gz, e.facing, e.hit_list, e.hitstop]
	e.gx = x
	e.gy = y
	e.gz = z
	e.facing = f
	e.hit_list = hits.keys()
	var m: Dictionary = Moves.get_move(mv)
	if hb != null:
		m = m.duplicate()
		m.hb = hb
	e.attack_check(m)
	for q in e.hit_list:
		hits[q] = true
	e.gx = s[0]
	e.gy = s[1]
	e.gz = s[2]
	e.facing = s[3]
	e.hit_list = s[4]
	e.hitstop = s[5]


# ------------------------------------------------------------------ une image
func _physics_process(_d: float) -> void:
	for n in [self, echo_n, pend, ground]:
		n.queue_redraw()
	if not is_instance_valid(e) or e.hp <= 0:
		# elle est tombée : le temps reprend, tout s'efface
		stop_t = 0
		dial = -1
		_clear_waves()
		modulate.a -= 0.03
		for n in [echo_n, pend, ground]:
			n.modulate.a = maxf(0.0, modulate.a)
		if modulate.a <= 0.0:
			queue_free()
		return
	if G.game.ultra_t > 0 or G.game.rewind_t > 0:
		return
	t += 1
	gold_t = maxi(0, gold_t - 1)
	if stop_t > 0:
		_stop_tick()
	else:
		_echo_tick()
		_pend_tick()
		_waves_tick()
		_dial_tick()
	_relay_tick()


func _band() -> Vector2:
	return G.band((G.arena_l + G.arena_r) * 0.5, e.gy)


# ------------------------------------------------------------------ l'écho
func _echo_tick() -> void:
	if e.spec in ["r_rewind", "r_jauge", "r_reflets"]:
		hist.clear()
		return
	var hot := false
	var hb = null
	if e.state == G.ST.ATTACK and e.move != null and e.hitstop <= 0:
		hot = e.mframe > e.move.startup and e.mframe <= e.move.startup + e.move.active
		hb = e.move.hb
	elif e.spec == "r_charge" and e.spec_n % 2 == 1:
		hot = true
		hb = Moves.get_move("e_rcharge").hb
	var on: bool = e.state == G.ST.ATTACK or (e.spec == "r_charge" and e.spec_n % 2 == 1)
	hist.push_front({"fr": e._current_frame(), "x": e.gx, "y": e.gy, "z": e.gz, "f": e.facing, "on": on, "hot": hot, "hb": hb})
	if hist.size() > HIST:
		hist.pop_back()
	var h = _echo()
	if h == null:
		echo_hits.clear()
		return
	echo_n.position = Vector2(roundf(h.x), roundf(h.y) - 0.5)
	if h.hot:
		_strike(h.x, h.y, h.z, h.f, "e_echo", h.hb, echo_hits)


func _echo() -> Variant:
	var i := ECHO if act < 3 else 32
	if hist.size() <= i or not hist[i].on:
		return null
	return hist[i]


## Une image de la Régente, dessinée sur un autre nœud
func _blit(n: Node2D, fr: Array, f: int, z: float, c: Color, at := Vector2.ZERO) -> void:
	var a: Dictionary = Enemy._anims["regent"][fr[0]]
	var i: int = fr[1]
	n.draw_set_transform(at + Vector2(0, -roundf(z)), 0.0, Vector2(f * e.vis_scale, e.vis_scale))
	var o := Vector2(a.origin[0], a.origin[1])
	if a.has("t"):
		var r := float(a.get("res", 1))
		var q: Array = a.t
		var j := i * 6
		n.draw_texture_rect_region(a.tex, Rect2(-o.x + q[j + 4] / r, -o.y + q[j + 5] / r, q[j + 2] / r, q[j + 3] / r), Rect2(q[j], q[j + 1], q[j + 2], q[j + 3]), c)
	else:
		n.draw_texture_rect_region(a.tex, Rect2(-o.x, -o.y, a.w, a.h), e.src_rect(a, i), c)
	n.draw_set_transform(Vector2.ZERO)


func _draw_echo() -> void:
	if not is_instance_valid(e):
		return
	if e.spec == "r_rewind":
		return
	var h = _echo()
	if h != null:
		var k := 0.5 + 0.12 * sin(t * 0.5)
		for d in [-3.0, 3.0]:
			echo_n.draw_set_transform(Vector2(d, 0))
			_blit(echo_n, h.fr, h.f, h.z, Color(0.2, 1.0, 0.4, 0.22))
		_blit(echo_n, h.fr, h.f, h.z, Color(0.45, 1.6, 0.6, k))


# ------------------------------------------------------------------ décisions
## Vrai si la Régente a choisi elle-même ce qu'elle fait (sinon elle marche et frappe comme un ennemi ordinaire)
func tick(p: Fighter) -> bool:
	if e.entering or p == null or p.state == G.ST.DEAD:
		return false
	if e.has_meta("jauge"):
		# banc d'essai --jauge=2 ou 3
		var j := int(e.get_meta("jauge"))
		e.remove_meta("jauge")
		while act < j:
			next_gauge()
		return true
	if not said:
		said = true
		_say("TOUT PEUT SE DÉFAIRE.", GREEN, true)
	stop_gap = maxi(0, stop_gap - 1)
	if Engine.get_physics_frames() % 80 == 0:
		e.armor = mini(e.armor + 1, 2 + act)
	if e.spec_cd <= 0:
		if bag.is_empty():
			bag = POOLS[act - 1].duplicate()
			bag.shuffle()
			if bag[0] == e.spec_last:
				bag.reverse()
		var n: String = bag.pop_front()
		return _go(n, LINES[n])
	# elle n'attend pas son tour pour frapper
	if e.attack_cd == 0 and not e.has_token and absf(p.gx - e.gx) < 230.0:
		G.tokens -= 1
		e.has_token = true
	return false


func _go(n: String, line: String) -> bool:
	e.token_release()
	e.spec = n
	e.spec_last = n
	e.spec_t = 0
	e.spec_n = 0
	e.spec_hit.clear()
	e.vx = 0.0
	e.gz = 0.0
	var p := e.pick_player()
	if p != null:
		e.facing = 1 if p.gx >= e.gx else -1
	e.vstat[n] = e.vstat.get(n, 0) + 1
	_say(line)
	return true


func _done(cd0: int, cd1: int, rest: int, dizzy := 0) -> void:
	e._spec_end(cd0, cd1, rest)
	e.spec_cd = int(e.spec_cd * [0.75, 0.6, 0.45][act - 1])
	e.invuln = 0
	e.ghosts.clear()
	if dizzy > 0:
		e.state = G.ST.HITSTUN
		e.stun = dizzy
		e.vx = 0.0


func spec_tick(p: Fighter) -> void:
	match e.spec:
		"r_charge": _charge(p)
		"r_spin": _spin(p)
		"r_leap": _leap(p)
		"r_stop": _stop_spec()
		"r_vague": _wave_spec()
		"r_cadran": _dial_spec()
		"r_reflets": _mirror(p)
		"r_eclair": _flash_spec(p)
		"r_pluie": _rain_spec()
		"r_jauge": _gauge_spec()
		"r_rewind": _rewind_spec()


func _frame(n: String, i: int) -> Array:
	return [n, clampi(i, 0, int(Enemy._anims["regent"][n].frames) - 1)]


## Trois ruées planées d'un bord à l'autre ; l'écho refait chacune d'elles
func _charge(p: Fighter) -> void:
	const WIND := 34
	var st := e.spec_n % 2
	if st == 0:
		if e.spec_t == 1:
			if p != null:
				var b := _band()
				e.set_meta("lane", clampf(p.gy, b.x + 6.0, b.y - 4.0))
				e.facing = 1 if p.gx >= e.gx else -1
			e._hazard().lane(float(e.get_meta("lane", e.gy)), e.facing, WIND, e)
		e.gy = lerpf(e.gy, float(e.get_meta("lane", e.gy)), 0.16)
		e.pose = _frame("thrust", mini(6, e.spec_t / 6))
		if e.spec_t >= WIND:
			e.spec_n += 1
			e.spec_t = 0
			e.spec_hit.clear()
			Audio.cue("sword", 2.0)
			Audio.cue("slide", -3.0)
		return
	e.pose = _frame("charge", (e.spec_t / 4) % 6)
	e.gx += e.facing * 10.5
	e.invuln = maxi(e.invuln, 2)
	e.ghosts.push_front(Vector2(e.gx - e.facing * 8.0, e.gy))
	if e.ghosts.size() > 5:
		e.ghosts.pop_back()
	if e.spec_t % 3 == 0:
		G.game.fx_dust(e.gx - e.facing * 18.0, e.gy)
	_strike(e.gx, e.gy, 0.0, e.facing, "e_rcharge", null, e.spec_hit)
	var out: bool = e.gx < G.arena_l + 46.0 if e.facing < 0 else e.gx > G.arena_r - 46.0
	if out or e.spec_t > 70:
		G.game.fx_dust(e.gx, e.gy)
		e.ghosts.clear()
		if e.spec_n < 5:
			e.spec_n += 1
			e.spec_t = 0
			e.invuln = 0
		else:
			_done(260, 350, 60, 64)


## Toupie : elle avance sur sa cible en fauchant tout autour, puis la tête lui tourne
func _spin(p: Fighter) -> void:
	const WIND := 34
	var last := WIND + 90 + act * 20
	if e.spec_t < WIND:
		e.pose = _frame("spin", e.spec_t * 5 / WIND)
		return
	if e.spec_t < last:
		var u := e.spec_t - WIND
		e.pose = _frame("spin", 5 + (u / 4) % 8)
		e.invuln = maxi(e.invuln, 2)
		if u % 16 == 0:
			Audio.cue("slide", -3.0)
			e.spec_hit.clear()
		if p != null:
			var v := 2.75
			e.gx += clampf(p.gx - e.gx, -v, v)
			e.gy += clampf(p.gy - e.gy, -v * 0.5, v * 0.5)
		_strike(e.gx, e.gy, 0.0, e.facing, "e_rspin", null, e.spec_hit)
		return
	e.invuln = 0
	e.pose = _frame("spin", 13 + (e.spec_t - last) / 5)
	if e.spec_t > last + 24:
		_done(260, 350, 60, 80)


## Bond : elle disparaît en l'air, son ombre suit la cible, puis la hache s'abat
func _leap(p: Fighter) -> void:
	const UP := 24
	var hang := 46 if act < 3 else 36
	if e.spec_t <= 16:
		e.pose = _frame("leap", e.spec_t / 5)
		return
	var u := e.spec_t - 16
	e.invuln = maxi(e.invuln, 2)
	if u == 1:
		G.game.fx_dust(e.gx - 10, e.gy)
		G.game.fx_dust(e.gx + 10, e.gy)
		Audio.cue("slide", -2.0)
	if u <= UP:
		e.gz = 420.0 * pow(float(u) / UP, 1.6)
		e.pose = _frame("leap", 5 + u / 5)
	elif u <= UP + hang:
		e.gz = 420.0
		if p != null and u < UP + hang - 14:
			e.gx = lerpf(e.gx, p.gx - e.facing * 40.0, 0.16)
			e.gy = lerpf(e.gy, p.gy, 0.16)
		e.gx = clampf(e.gx, G.arena_l + 40.0, G.arena_r - 40.0)
	elif u <= UP + hang + 11:
		e.pose = _frame("leap", 10)
		e.gz = maxf(0.0, 420.0 * (1.0 - pow(float(u - UP - hang) / 11.0, 1.4)))
		if u == UP + hang + 11:
			e.gz = 0.0
			var x := e.gx
			e.gx += e.facing * 44.0          # c'est la hache qui frappe, devant elle
			e._quake(false)
			e.gx = x
			e.spec_n += 1
	else:
		var w := u - UP - hang - 11
		e.invuln = 0
		e.pose = _frame("leap", 11 + w / 4)
		if w > 20 and e.spec_n < act:
			e.spec_t = 17
			if p != null:
				e.facing = 1 if p.gx >= e.gx else -1
		elif w > 44:
			_done(250, 330, 60, 45)


# ------------------------------------------------------------------ arrêt du temps
func _stop_spec() -> void:
	e.invuln = maxi(e.invuln, 2)
	if e.spec_t == 1:
		# des bulles assez proches de chacun, bien écartées entre elles
		bubbles.clear()
		var b := _band()
		var xs: Array = []
		for p in _heroes():
			xs.append(clampf(p.gx + (150.0 if p.gx < (G.arena_l + G.arena_r) * 0.5 else -150.0) * randf_range(0.7, 1.1), G.arena_l + 60.0, G.arena_r - 60.0))
		while xs.size() < 2:
			xs.append(randf_range(G.arena_l + 60.0, G.arena_r - 60.0))
		for x in xs:
			if bubbles.any(func(q): return absf(q.x - x) < 90.0):
				continue
			bubbles.append(Vector2(x, randf_range(b.x + 22.0, b.y - 18.0)))
		Audio.cue("metal_hit", 0.0)
	if e.spec_t <= WARN:
		e.pose = _frame("stop", e.spec_t / 8)
		if e.spec_t in [35, 70, 95]:
			Audio.cue("metal_hit", -4.0)
		if e.spec_t == 34:
			G.game.fx_text(G.game.cam_x + 320.0, e.gy, 130, "DANS UNE BULLE !", GREEN, true)
		if e.spec_t == WARN:
			stop_t = STOP
			gold_t = 14
			frozen = _heroes().filter(func(p): return not _safe(p))
			G.shake = maxf(G.shake, 5.0)
			Audio.cue("metal", 2.0)
		return
	if stop_t > 0:
		e.pose = _frame("stop", 11)
		return
	var u := e.spec_t - WARN - STOP
	e.pose = _frame("release", u / 5)
	if u >= 38:
		bubbles.clear()
		stop_gap = 700
		# le temps lui a tout pris : c'est l'ouverture
		_done(220, 300, 70, 84)
		G.game.fx_text(e.gx, e.gy - 4, 84, "ESSOUFFLÉE !", GOLD)


func _safe(p) -> bool:
	return bubbles.any(func(b): return Vector2((p.gx - b.x) / (BUB.x + 6.0), (p.gy - b.y) / (BUB.y + 5.0)).length() < 1.0)


func _stop_tick() -> void:
	stop_t -= 1
	frozen = frozen.filter(func(p): return is_instance_valid(p) and p.hp > 0)
	for p in frozen:
		p.hitstop = 3                        # figé : ni commandes, ni gravité
	if stop_t == 22:
		# une seule entaille, pour tous ceux que le temps a pris
		Audio.cue("sword", 3.0)
		for p in frozen:
			if p.invuln > 0:
				continue
			p.hitstop = 0
			var f := e.facing
			e.facing = 1 if p.gx >= e.gx else -1
			p.take_hit(e, Moves.get_move("e_rstop"))
			e.facing = f
			G.game.fx_spark(p.gx, p.gy + 1, p.gz + 40.0, true, p)
		frozen.clear()
	if stop_t == 0:
		gold_t = 10


## Banc d'essai : le robot court vers la bulle la plus proche, et quitte la ligne du balancier
static func bot_help(p: Player, h: Dictionary) -> void:
	if not is_instance_valid(cur) or not is_instance_valid(cur.e) or cur.e.hp <= 0:
		return
	if cur.dial > 56 and p.gz <= 0.0:
		var q := Vector2((p.gx - cur.dial_c.x) / DIAL.x, (p.gy - cur.dial_c.y) / DIAL.y)
		for a in cur._hands():
			if absf(angle_difference(q.angle(), a)) < 0.35:
				h.jump = p.demo_frame % 6 < 3
	if cur.e.spec == "r_stop" and cur.e.spec_t > 20 and cur.e.spec_t < WARN + STOP and not cur.bubbles.is_empty():
		var b: Vector2 = cur.bubbles[0]
		for q in cur.bubbles:
			if absf(q.x - p.gx) < absf(b.x - p.gx):
				b = q
		for k in ["attack", "jump", "super", "dodge"]:
			if h.has(k):
				h[k] = false
		h.right = b.x > p.gx + 8.0
		h.left = b.x < p.gx - 8.0
		h.down = b.y > p.gy + 4.0
		h.up = b.y < p.gy - 4.0
		h.run = absf(b.x - p.gx) > 60.0


# ------------------------------------------------------------------ échos détachés (vague, reflets, pluie)
func _spawn_wave(k: String, x: float, y: float, f: int, wait: int) -> void:
	var n := Node2D.new()
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var w := {"n": n, "kind": k, "x": x, "y": y, "z": 0.0 if k == "run" else 420.0, "f": f, "t": -wait, "wait": wait, "hits": {}}
	n.position = Vector2(roundf(x), roundf(y))
	n.draw.connect(_draw_wave.bind(w))
	G.game.world.add_child(n)
	waves.append(w)


func _clear_waves() -> void:
	for w in waves:
		if is_instance_valid(w.n):
			w.n.queue_free()
	waves.clear()


func _waves_tick() -> void:
	for w in waves:
		w.t += 1
		if w.t <= 0:
			w.n.queue_redraw()
			continue
		if w.kind == "run":
			if w.t == 1:
				Audio.cue("slide", -8.0)
			w.x += w.f * 9.5
			_strike(w.x, w.y, 0.0, w.f, "e_echo", Moves.get_move("e_rcharge").hb, w.hits)
			if w.x < G.arena_l - 80.0 or w.x > G.arena_r + 80.0:
				w.t = 999
		else:
			w.z = maxf(0.0, 420.0 * (1.0 - pow(minf(1.0, w.t / 11.0), 1.4)))
			if w.t == 11:
				G.shake = maxf(G.shake, 3.0)
				Audio.cue("metal_hit", -5.0)
				G.game.fx_dust(w.x - 12, w.y)
				G.game.fx_dust(w.x + 12, w.y)
				_smite(func(p): return p.gz < 40.0 and Vector2((p.gx - w.x) / 46.0, (p.gy - w.y) / 17.0).length() < 1.0, "e_rfall", w.x)
			if w.t > 34:
				w.t = 999
		w.n.position = Vector2(roundf(w.x), roundf(w.y))
		w.n.queue_redraw()
	for w in waves:
		if w.t >= 999:
			w.n.queue_free()
	waves = waves.filter(func(w): return w.t < 999)


func _draw_wave(w: Dictionary) -> void:
	if not is_instance_valid(e):
		return
	if w.t <= 0:
		if w.has("still"):
			_blit(w.n, _frame("thrust", mini(6, (w.wait + w.t) / 7)), w.f, 0.0, Color(0.95, 1.02, 0.96))      # le seul indice : un reflet n'a pas d'ombre
			w.n.draw_set_transform(Vector2.ZERO)
		return
	var a := 0.75 if w.t < 22 or w.kind == "run" else maxf(0.0, 0.75 - (w.t - 22) * 0.06)
	var fr: Array = _frame("charge", (w.t / 4) % 6) if w.kind == "run" else _frame("leap", 10 if w.t < 11 else 11 + (w.t - 11) / 4)
	if w.kind == "run":
		for i in 3:
			w.n.draw_set_transform(Vector2.ZERO)
			_blit_at(w.n, Vector2(-w.f * 16.0 * (i + 1), 0), fr, w.f, w.z, Color(0.2, 1.0, 0.4, 0.20 - i * 0.05))
	_blit_at(w.n, Vector2.ZERO, fr, w.f, w.z, Color(0.45, 1.6, 0.6, a))


func _blit_at(n: Node2D, at: Vector2, fr: Array, f: int, z: float, c: Color) -> void:
	_blit(n, fr, f, z, c, at)


## Touche tous les héros qui remplissent la condition (chacun a son répit après un coup)
func _smite(ok: Callable, mv: String, from_x: float) -> void:
	for p in _heroes():
		if p.invuln > 0 or p.fall_on or p.state in [G.ST.KNOCKDOWN, G.ST.GETUP, G.ST.AIRBORNE] or t - int(dial_cd.get(p, -99)) < 40 or not ok.call(p):
			continue
		dial_cd[p] = t
		var f := e.facing
		e.facing = 1 if p.gx >= from_x else -1
		p.take_hit(e, Moves.get_move(mv))
		e.facing = f
		G.game.fx_spark(p.gx, p.gy + 1, p.gz + 36.0, true, p)


## Les couloirs de la salle, du fond vers le bord
func _lane(i: int) -> float:
	var b := _band()
	return lerpf(b.x + 14.0, b.y - 10.0, i / 2.0)


## Jauge 1 : trois volées d'échos ; à chacune, un seul couloir sur trois est sûr
func _wave_spec() -> void:
	const GAP := 74
	var n := (e.spec_t - 20) / GAP
	e.pose = _frame("stop", e.spec_t / 5) if e.spec_t < 20 + GAP * 3 else _frame("release", (e.spec_t - 20 - GAP * 3) / 5)
	if e.spec_t >= 20 and (e.spec_t - 20) % GAP == 0 and n < 3:
		var safe := randi() % 3
		if safe == int(get_meta("safe", -1)):
			safe = (safe + 1) % 3
		set_meta("safe", safe)
		var f := 1 if randf() < 0.5 else -1
		for i in 3:
			if i != safe:
				_spawn_wave("run", G.arena_l - 60.0 if f > 0 else G.arena_r + 60.0, _lane(i), f, 44)
				f = -f
		Audio.cue("metal_hit", -4.0)
	if e.spec_t > 20 + GAP * 3 + 36:
		_done(230, 300, 50, 60)


## Jauge 2 : elle se dédouble autour du héros ; les trois chargent l'une après l'autre, une seule est de chair
func _mirror(p: Fighter) -> void:
	const WIND := 52
	e.invuln = maxi(e.invuln, 2) if e.spec_t < WIND else e.invuln
	if e.spec_t == 1:
		Tech.spawn("blink", e, e.gx, e.gy)
		var cx := clampf(p.gx if p != null else e.gx, G.arena_l + 190.0, G.arena_r - 190.0)
		var real := randi() % 3
		var order := [0, 1, 2]
		order.shuffle()
		for i in 3:
			var x: float = cx + [-215.0, 215.0, -215.0 if randf() < 0.5 else 215.0][i]
			var f := 1 if x < cx else -1
			var wait: int = WIND + order[i] * 24
			x = clampf(x, G.arena_l + 30.0, G.arena_r - 30.0)
			if i == real:
				e.gx = x
				e.gy = _lane(i)
				e.facing = f
				e.set_meta("go", wait)
				Tech.spawn("blink", e, e.gx, e.gy)
			else:
				_spawn_wave("run", x, _lane(i), f, wait)
				waves[-1]["still"] = true
			e._hazard().lane(_lane(i), f, wait, e)
		return
	var go := int(e.get_meta("go", WIND))
	if e.spec_t < go:
		e.pose = _frame("thrust", mini(6, e.spec_t / 7))
		return
	if e.spec_t == go:
		e.spec_hit.clear()
		Audio.cue("sword", 2.0)
	var out: bool = e.gx < G.arena_l + 40.0 and e.facing < 0 or e.gx > G.arena_r - 40.0 and e.facing > 0
	if e.spec_n == 0 and not out and e.spec_t < go + 70:
		e.pose = _frame("charge", (e.spec_t / 4) % 6)
		e.gx += e.facing * 10.0
		_strike(e.gx, e.gy, 0.0, e.facing, "e_rcharge", null, e.spec_hit)
		return
	e.spec_n = 1
	e.pose = _frame("release", 3)
	if waves.is_empty():
		_done(200, 270, 60, 90)


## Jauge 3 : une pluie d'échos, là où se tient chaque héros et tout autour
func _rain_spec() -> void:
	const N := 11
	e.pose = _frame("stop", e.spec_t / 5) if e.spec_t < 20 + N * 15 else _frame("release", (e.spec_t - 20 - N * 15) / 5)
	if e.spec_t >= 20 and e.spec_t < 20 + N * 15 and (e.spec_t - 20) % 15 == 0:
		var h := _heroes()
		var b := _band()
		var i := (e.spec_t - 20) / 15
		if not h.is_empty():
			var q: Fighter = h[i % h.size()]
			var o := Vector2.ZERO if i % 2 == 0 else Vector2(randf_range(60.0, 110.0) * (1 if randf() < 0.5 else -1), randf_range(-30.0, 30.0))
			_spawn_wave("drop", clampf(q.gx + o.x, G.arena_l + 30.0, G.arena_r - 30.0), clampf(q.gy + o.y, b.x + 6.0, b.y - 6.0), 1 if i % 2 == 0 else -1, 40)
	if e.spec_t > 20 + N * 15 + 60:
		_done(190, 250, 50, 60)


## Jauge 3 : elle surgit à côté du héros, frappe, disparaît, cinq fois de suite ; un cercle montre où elle va reparaître
func _flash_spec(p: Fighter) -> void:
	const WARNF := 26
	const HIT := 18
	var u := e.spec_t % (WARNF + HIT)
	if e.spec_n >= 5:
		e.pose = _frame("release", mini(7, (e.spec_t - (WARNF + HIT) * 5) / 6))
		e.modulate.a = 1.0
		if e.spec_t > (WARNF + HIT) * 5 + 30:
			_done(190, 250, 60, 110)
			G.game.fx_text(e.gx, e.gy - 4, 84, "ESSOUFFLÉE !", GOLD)
		return
	if u == 1:
		Tech.spawn("blink", e, e.gx, e.gy)
		var b := _band()
		if p != null:
			var sd := -1 if e.spec_n % 2 == 0 else 1
			if p.gx + sd * 74.0 < G.arena_l + 24.0 or p.gx + sd * 74.0 > G.arena_r - 24.0:
				sd = -sd
			slash_at = Vector2(p.gx + sd * 74.0, clampf(p.gy, b.x + 6.0, b.y - 4.0))
			e.facing = -sd
		e.gx = slash_at.x
		e.gy = slash_at.y
		e.spec_hit.clear()
	if u < WARNF:
		e.invuln = maxi(e.invuln, 2)
		e.pose = _frame("attack", u * 7 / WARNF)
		return
	if u == WARNF:
		Audio.cue("sword", 2.0)
	e.pose = _frame("attack", 7 + (u - WARNF) * 9 / HIT)
	if u < WARNF + 7:
		_strike(e.gx, e.gy, 0.0, e.facing, "e_rslash", null, e.spec_hit)
	if u == WARNF + HIT - 1:
		e.spec_n += 1


# ------------------------------------------------------------------ le cadran
const DIAL := Vector2(300.0, 62.0)
const DIAL_LEN := 330

func _dial_spec() -> void:
	var m := (G.arena_l + G.arena_r) * 0.5
	var b := _band()
	if e.spec_t == 1:
		Tech.spawn("blink", e, e.gx, e.gy)
		e.gx = m
		e.gy = b.x + 52.0
		dial_c = Vector2(m, b.x + 52.0)
		dial = 0
		G.game.fx_text(m, e.gy, 140, "SAUTE L'AIGUILLE !" if act == 2 else "SAUTE LES AIGUILLES !", GREEN, true)
	e.invuln = maxi(e.invuln, 2)
	e.pose = _frame("stop", 4 + (e.spec_t / 8) % 6)
	if dial < 0 and e.spec_t > 10:
		_done(210, 280, 60, 120)
		G.game.fx_text(e.gx, e.gy - 4, 84, "ESSOUFFLÉE !", GOLD)


## Angles des aiguilles : [grande, petite éventuelle] ; elles accélèrent peu à peu
func _hands() -> Array:
	var u := maxf(0.0, dial - 56.0)
	var a := -PI * 0.5 + u * 0.026 + u * u * 0.00007
	return [a] if act == 2 else [a, PI * 0.5 - u * 0.017]


func _dial_tick() -> void:
	if dial < 0:
		return
	if e.spec != "r_cadran":
		dial = -1
		return
	dial += 1
	if dial % 30 == 0:
		Audio.cue("metal_hit", -10.0)
	if dial > DIAL_LEN + 56:
		dial = -1
		return
	if dial <= 56:
		return
	for h in _hands():
		var v := Vector2(cos(h), sin(h))
		_smite(func(p):
			if p.gz > 12.0:
				return false
			var q := Vector2((p.gx - dial_c.x) / DIAL.x, (p.gy - dial_c.y) / DIAL.y)
			var l := q.length()
			return l > 0.06 and l < 1.05 and q.dot(v) > 0.0 and absf(q.cross(v)) < 0.065, "e_rhand", dial_c.x)


func _draw_dial() -> void:
	var k := clampf(dial / 40.0, 0.0, 1.0) * clampf((DIAL_LEN + 56 - dial) / 20.0, 0.0, 1.0)
	_ell(ground, dial_c, DIAL, Color(0.1, 0.5, 0.3, 0.20 * k))
	_ell(ground, dial_c, DIAL, Color(GREEN, 0.9 * k), 2.0)
	_ell(ground, dial_c, DIAL * 0.9, Color(GREEN, 0.4 * k), 1.0)
	for i in 12:
		var v := Vector2(cos(TAU * i / 12.0) * DIAL.x, sin(TAU * i / 12.0) * DIAL.y)
		ground.draw_line(dial_c + v * 0.82, dial_c + v * 0.97, Color(GOLD, 0.9 * k), 4.0 if i % 3 == 0 else 2.0)
	var hot := dial > 56
	for h in _hands():
		var v := Vector2(cos(h) * DIAL.x, sin(h) * DIAL.y)
		var w := Vector2(cos(h + PI * 0.5) * DIAL.x, sin(h + PI * 0.5) * DIAL.y) * 0.055
		var c := Color(1.0, 0.35, 0.2) if hot else Color(1.0, 0.85, 0.4)
		var bl: float = 1.0 if hot else 0.4 + 0.4 * sin(dial * 0.6)
		ground.draw_colored_polygon(PackedVector2Array([dial_c - w * 0.6, dial_c + v * 0.7 - w, dial_c + v, dial_c + v * 0.7 + w, dial_c + w * 0.6]), Color(c, 0.45 * bl * k))
		ground.draw_line(dial_c, dial_c + v, Color(1.0, 0.95, 0.8, bl * k), 2.5)


# ------------------------------------------------------------------ le balancier et les relais
func _angle() -> float:
	return SWING * minf(1.0, pend_t / 200.0) * sin(pend_t * TAU / 168.0)


## Où est la lame : (x, hauteur du bord)
func _blade() -> Vector2:
	var a := _angle()
	return Vector2((G.arena_l + G.arena_r) * 0.5 + sin(a) * ROD, 8.0 + ROD * (1.0 - cos(a)) + maxf(0.0, 380.0 - pend_t * 5.0))


func _pend_tick() -> void:
	if pend_t < 0:
		return
	pend_t += 1
	var a := _angle()
	if pend_t > 90 and pend_t % 168 == 42:
		pend_side += 1
		var h := _heroes()
		if pend_side % 2 == 0 and not h.is_empty():
			var b := _band()
			pend_goal = clampf(h.pick_random().gy, b.x + 12.0, b.y - 12.0)      # il change de ligne en haut de sa course
	if absf(a) > SWING * 0.7 or pend_t < 90:
		pend_lane = move_toward(pend_lane, pend_goal, 2.0)
	pend.position = Vector2(roundf((G.arena_l + G.arena_r) * 0.5), roundf(pend_lane))
	if pend_t % 84 == 0:
		Audio.cue("slide", 0.0)
	var c := _blade()
	for p in _heroes():
		if p.invuln > 0 or p.state in [G.ST.KNOCKDOWN, G.ST.GETUP, G.ST.AIRBORNE] or t - int(pend_cd.get(p, -99)) < 50:
			continue
		if absf(p.gx - c.x) < 48.0 and absf(p.gy - pend_lane) < 13.0 and p.gz + p.body_h > c.y and p.gz < c.y + 110.0:
			pend_cd[p] = t
			var f := e.facing
			e.facing = 1 if cos(pend_t * TAU / 168.0) > 0.0 else -1
			p.take_hit(e, Moves.get_move("e_pendule"))
			e.facing = f
			G.game.fx_spark(p.gx, p.gy + 1, p.gz + 40.0, true, p)


func _open_relays() -> void:
	var b := _band()
	for q in [[96.0, b.x + 14.0], [G.GAME_W - 96.0, b.x + 14.0], [G.GAME_W * 0.5, b.y - 6.0]]:
		var o := Prop.new()
		o.setup("kairos_relais", "chicken" if relays.is_empty() else "")
		o.hp = 6
		o.hp_max = 6
		o.gx = G.arena_l + q[0]
		o.gy = q[1]
		G.game.world.add_child(o)
		o.sync_node()
		G.game.fx_dust(o.gx, o.gy)
		relays.append(o)


func _alive() -> Array:
	return relays.filter(func(o): return is_instance_valid(o) and not o.broken)


func _relay_tick() -> void:
	if act < 3 or rewound or relays.is_empty():
		return
	var n := _alive().size()
	if n < int(get_meta("left", 3)):
		set_meta("left", n)
		G.game.fx_text(e.gx, e.gy - 4, 96, "RELAIS : %d" % n if n > 0 else "PLUS DE REMBOBINAGE !", GREEN, n == 0)


# ------------------------------------------------------------------ elle rembobine sa mort
func saves() -> bool:
	return act == 3 and not rewound and not _alive().is_empty()


## Une jauge vidée : elle ne meurt pas, elle passe à la suivante
func holds() -> bool:
	return act < 3


## Combien de jauges restent, celle-ci comprise (barre de vie du HUD)
func gauges() -> int:
	return 4 - act


func next_gauge() -> void:
	act += 1
	e.spd *= 1.1
	e.vstat.phase = act
	e.hp = 1
	e.state = G.ST.IDLE
	e.move = null
	e.stun = 0
	e.vz = 0.0
	e.vx = 0.0
	e.juggles = 0
	bag.clear()
	stop_t = 0
	bubbles.clear()
	dial = -1
	_clear_waves()
	_go("r_jauge", ["", "TU CROYAIS EN FINIR ?", "ASSEZ. QUE LE PENDULE TOMBE !"][act - 1])
	gold_t = 14
	G.shake = maxf(G.shake, 8.0)
	Audio.cue("metal", 3.0)


## Entre deux jauges : une onde repousse tout le monde, la barre se remplit, et le combat change de règles
func _gauge_spec() -> void:
	const LEN := 110
	e.invuln = maxi(e.invuln, 2)
	e.pose = _frame("stop", e.spec_t / 7) if e.spec_t < 78 else _frame("release", (e.spec_t - 78) / 4)
	if e.spec_t == 6:
		for i in 3:
			var fx: Fx = G.game._fx("ring", e.gx, e.gy, 2.0, 40 + i * 14)
			fx.size = 300.0
			fx.col = GREEN
		for p in _heroes():
			if p.gz < 60.0 and p.invuln <= 0:
				p.vx = signf(p.gx - e.gx) * 7.0
	if e.spec_t == 24:
		G.game.fx_text(G.game.cam_x + 320.0, e.gy, 140, "%s · %s" % [["", "II", "III"][act - 1], NAMES[act - 1]], GREEN if act == 2 else GOLD, true)
	e.hp = maxi(1, roundi(e.hp_max * clampf((e.spec_t - 20) / 70.0, 0.0, 1.0)))
	if e.spec_t % 10 == 0 and e.spec_t < 90:
		Audio.cue("metal_hit", -9.0)
	if act == 3 and e.spec_t == 60:
		_open_relays()
		pend_t = 0
		var b := _band()
		pend_lane = b.x + 52.0
		pend_goal = pend_lane
		G.game.fx_text(G.game.cam_x + 320.0, e.gy, 100, "BRISE LES RELAIS !", GREEN, true)
	if act == 2 and e.spec_t == 60:
		# de quoi tenir : un repas, un seul
		var pk := Pickup.new()
		pk.setup("chicken", G.arena_l + (110.0 if e.gx > (G.arena_l + G.arena_r) * 0.5 else G.GAME_W - 110.0), _band().y - 20.0)
		G.game.world.add_child(pk)
	if e.spec_t >= LEN:
		e.hp = e.hp_max if not "--low" in OS.get_cmdline_user_args() else 12      # banc : jauges presque vides
		_done(40, 70, 20)


## Appelé à la place de sa mort
func rewind() -> void:
	rewound = true
	e.hp = 1
	e.state = G.ST.IDLE
	e.move = null
	e.stun = 0
	e.vz = 0.0
	e.juggles = 0
	rew_hp = roundi(e.hp_max * 0.11 * _alive().size())
	_go("r_rewind", "NON. ON RECOMMENCE.")
	rew_from = 0
	gold_t = 14
	Audio.cue("metal", 3.0)
	G.game.fx_text(G.game.cam_x + 320.0, e.gy, 130, "REMBOBINAGE !", GREEN, true)


func _rewind_spec() -> void:
	const LEN := 100
	e.invuln = maxi(e.invuln, 2)
	e.pose = _frame("rewind", e.spec_t / 5)
	if e.spec_t < LEN:
		# elle refait à l'envers ses dernières secondes
		var i := mini(e.spec_t * 2, hist.size() - 1)
		if i >= 0:
			e.gx = hist[i].x
			e.gy = hist[i].y
			e.gz = 0.0
			if e.spec_t > 6 and e.spec_t < LEN - 14:
				e.pose = hist[i].fr
				e.facing = hist[i].f
				e.gz = hist[i].z
		e.ghosts.push_front(Vector2(e.gx, e.gy))
		if e.ghosts.size() > 5:
			e.ghosts.pop_back()
		e.hp = maxi(1, roundi(rew_hp * float(e.spec_t) / LEN))
		if e.spec_t % 12 == 0:
			Audio.cue("slide", -6.0)
		return
	if e.spec_t == LEN:
		e.hp = rew_hp
		e.gz = 0.0
		hist.clear()
		for o in _alive():
			o.hp = 0
			o._break(1 if o.gx > e.gx else -1)
		_say("LES RELAIS ONT GRILLÉ !", GREEN)
	e.pose = _frame("release", (e.spec_t - LEN) / 5)
	if e.spec_t > LEN + 36:
		_done(70, 110, 20)


# ------------------------------------------------------------------ dessin
func _ell(c: CanvasItem, o: Vector2, r: Vector2, col: Color, w := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		pts.append(o + Vector2(cos(TAU * i / 32.0) * r.x, sin(TAU * i / 32.0) * r.y))
	if w > 0.0:
		c.draw_polyline(pts, col, w)
	else:
		c.draw_colored_polygon(pts.slice(0, 32), col)


func _draw_ground() -> void:
	if not is_instance_valid(e):
		return
	if dial >= 0:
		_draw_dial()
	for w in waves:
		if w.t > 11 or w.has("still"):
			continue
		var q := clampf((w.wait + w.t) / float(w.wait), 0.0, 1.0)
		if w.kind == "drop":
			_ell(ground, Vector2(w.x, w.y), Vector2(46.0, 17.0) * (0.35 + 0.65 * q), Color(0, 0, 0, 0.25 + 0.3 * q))
			_ell(ground, Vector2(w.x, w.y), Vector2(46.0, 17.0), Color(1.0, 0.4, 0.25, 0.9), 1.5)
		elif w.t <= 0:
			var al := 0.12 + 0.16 * absf(sin(w.t * 0.3))
			ground.draw_rect(Rect2(G.arena_l, w.y - 14.0, G.arena_r - G.arena_l, 28.0), Color(1.0, 0.35, 0.2, al))
			for i in 7:
				var ax: float = G.arena_l + 60.0 + i * 90.0 + w.f * 40.0 * q
				ground.draw_polyline(PackedVector2Array([Vector2(ax - w.f * 8.0, w.y - 7.0), Vector2(ax, w.y), Vector2(ax - w.f * 8.0, w.y + 7.0)]), Color(1.0, 0.7, 0.4, 0.8), 2.0)
	if e.spec == "r_eclair" and e.spec_n < 5 and e.spec_t % 44 < 26:
		var q := (e.spec_t % 44) / 26.0
		_ell(ground, slash_at + Vector2(e.facing * 40.0, 0), Vector2(70.0, 20.0), Color(1.0, 0.35, 0.2, 0.12 + 0.2 * q))
		_ell(ground, slash_at + Vector2(e.facing * 40.0, 0), Vector2(70.0, 20.0) * (1.6 - 0.6 * q), Color(1.0, 0.5, 0.3, 0.9), 1.5)
	for b in bubbles:
		var k := 0.5 + 0.5 * sin(t * 0.2)
		_ell(ground, b, BUB, Color(GREEN, 0.3))
		_ell(ground, b, BUB, Color(GREEN, 0.95), 2.0)
		if e.spec == "r_stop" and e.spec_t < WARN:
			_ell(ground, b, BUB * (2.2 - 1.2 * e.spec_t / float(WARN)), Color(GREEN, 0.5 + 0.4 * k), 1.5)
	if pend_t >= 0:
		# la ligne que balaie le balancier, et l'ombre de la lame
		var x := (G.arena_l + G.arena_r) * 0.5
		var a := minf(1.0, pend_t / 60.0)
		ground.draw_rect(Rect2(x - 262.0, pend_lane - 12.0, 524.0, 24.0), Color(1.0, 0.35, 0.2, 0.10 * a))
		for s in [-12.0, 12.0]:
			ground.draw_line(Vector2(x - 262.0, pend_lane + s), Vector2(x + 262.0, pend_lane + s), Color(1.0, 0.45, 0.25, 0.55 * a), 1.0)
		var c := _blade()
		var q := clampf(1.0 - c.y / 260.0, 0.25, 1.0)
		_ell(ground, Vector2(c.x, pend_lane), Vector2(54.0, 11.0) * q, Color(0, 0, 0, 0.5 * q * a))


func _draw_pend() -> void:
	if pend_t < 0:
		return
	# pivot hors de l'écran, au-dessus de la ligne
	var c := _blade()
	var a := _angle()
	var s := (ROD + 14.0) / pend_tex.get_height()
	var w := pend_tex.get_width() * s
	var up := maxf(0.0, 380.0 - pend_t * 5.0)
	for i in ([1, 0] if absf(a) < SWING * 0.8 and stop_t <= 0 else [0]):
		var b: float = a - i * 0.09 * signf(cos(pend_t * TAU / 168.0))
		pend.draw_set_transform(Vector2(0, -8.0 - ROD - up), -b, Vector2.ONE)
		pend.draw_texture_rect(pend_tex, Rect2(-w * 0.5, -14.0, w, ROD + 14.0), false, Color(1, 1, 1, 0.28 if i > 0 else 1.0))
	pend.draw_set_transform(Vector2.ZERO)
	if c.y < 30.0 and stop_t <= 0:
		for i in 4:
			pend.draw_line(Vector2(c.x - pend.position.x + randf_range(-20, 20), -randf() * 8.0), Vector2(c.x - pend.position.x + randf_range(-40, 40), -randf() * 26.0), Color(1.0, 0.95, 0.6, 0.8), 1.0)


func _draw() -> void:
	if not is_instance_valid(e) or G.game == null:
		return
	var r := Rect2(G.game.cam_x - 10.0, G.game.cam_y - 10.0, G.GAME_W + 20.0, G.GAME_H + 20.0)
	# relais : un fil de lumière jusqu'à elle
	if e.hp > 0 and not rewound or e.spec == "r_rewind":
		for o in _alive():
			var a := Vector2(o.gx, o.gy - 58.0)
			var b := Vector2(e.gx, e.gy - e.gz - 60.0)
			var pts := PackedVector2Array()
			for i in 13:
				var k := i / 12.0
				pts.append(a.lerp(b, k) + Vector2(0, -30.0 * sin(PI * k)) + (Vector2(randf_range(-3, 3), randf_range(-3, 3)) if i % 12 != 0 else Vector2.ZERO))
			draw_polyline(pts, Color(0.35, 1.0, 0.75, 0.22), 5.0)
			draw_polyline(pts, Color(0.85, 1.0, 0.95, 0.6), 1.2)
	if stop_t > 0:
		draw_rect(r, Color(0.02, 0.16, 0.14, 0.52))
		for i in 40:
			var y := fposmod(i * 47.3, G.GAME_H + 20.0)
			draw_line(r.position + Vector2(0, y), r.position + Vector2(r.size.x, y), Color(0.5, 1.0, 0.7, 0.05), 1.0)
		# cadran de l'arrêt, au-dessus d'elle
		var c := Vector2(e.gx, e.gy - 150.0)
		draw_arc(c, 17.0, 0, TAU, 32, Color(GREEN, 0.9), 2.0)
		draw_line(c, c + Vector2.UP.rotated(TAU * (1.0 - float(stop_t) / STOP)) * 14.0, Color(0.95, 1.0, 0.95), 2.0)
	for b in bubbles:
		# dôme de la bulle
		var pts := PackedVector2Array()
		for i in 25:
			var u := PI + PI * i / 24.0
			pts.append(b + Vector2(cos(u) * BUB.x, sin(u) * 106.0))
		var dome := pts.duplicate()
		for i in 13:
			var u := PI * i / 12.0
			dome.append(b + Vector2(cos(u) * BUB.x, sin(u) * BUB.y) * 0.999)
		draw_colored_polygon(dome, Color(0.4, 1.0, 0.5, 0.20 if stop_t > 0 else 0.08))
		draw_polyline(pts, Color(GREEN, 0.9 if stop_t > 0 else 0.45), 1.5)
	if e.spec == "r_rewind":
		# bande qui défile à l'envers
		draw_rect(r, Color(0.1, 0.5, 0.3, 0.16))
		for i in 16:
			var y := fposmod(i * 61.7 - t * 9.0, G.GAME_H + 20.0)
			draw_rect(Rect2(r.position.x, r.position.y + y, r.size.x, randf_range(1.0, 5.0)), Color(0.7, 1.0, 0.8, 0.16))
	if gold_t > 0:
		draw_rect(r, Color(0.85, 1.0, 0.9, gold_t / 14.0 * 0.7))
