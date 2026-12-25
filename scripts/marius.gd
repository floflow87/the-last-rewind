class_name Marius
extends Patron
## MARIUS KAIROS, créateur du Pendule : dernier boss du jeu, au Cœur. Trois jauges, trois combats.
## 1. L'INVENTEUR : canne à la main, ruées, roues dentées lancées au sol, aiguilles qui pleuvent.
## 2. LE PROJECTIONNISTE : il repasse le film du joueur (ses propres coups se retournent contre lui),
##    et les faisceaux des projecteurs balaient la salle.
## 3. LE PENDULE : il ne fait plus qu'un avec la machine. Séismes, éventail d'aiguilles, grande fauche,
##    charge à la lance, sous le balancier. Sa cuirasse arrête presque tout : on frappe quand le cœur est à découvert.

const NAMES := ["L'INVENTEUR", "LE PROJECTIONNISTE", "LE PENDULE"]
const FILM := 150                # images du joueur rejouées
const LAG := 34                  # le temps de lire l'annonce avant que le film parte
var reel := {}                   # héros -> ses dernières images
var play: Array = []             # films en cours : {n, p, l, i, hits}
var spots: Array = []            # faisceaux : {x, y, v, t, wait, vy}
var open_t := 0                  # cœur à découvert
var unveil := 0                  # dévoilement en cours (image), 0 : non
var shown := false
var crew: Array = []             # sbires appelés
var crew_cd := 420               # avant le prochain appel
var rain: Array = []             # flèches qui restent à tomber : [combien, cadence, compteur]
var calls: Array = []            # rais de projecteur où ils apparaissent : {x, y, t}

const LEADER := 34               # images par chiffre du décompte
const REVEAL := 34 + LEADER * 3  # la lumière se fait
const UNVEIL := REVEAL + 170
const CREW := [["extra", "usher"], ["stunt", "camera", "extra"], ["automat", "clocker", "stunt"]]


static func attach_marius(who: Enemy) -> Marius:
	var r := Marius.new()
	r.shard_tex = Seance.img("engrenage")
	r.hello = "J'AI CONSTRUIT TOUT CECI POUR UNE SEULE SÉANCE."
	r.bye = "ARRÊTEZ… LE… FILM…"
	r.tired = "LE CŒUR EST À DÉCOUVERT !"
	Regent.setup(r, who)
	r.pend_tex = Seance.img("balancier")
	return r


func pool() -> Array:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--coups="):
			return a.trim_prefix("--coups=").split(",")
	return [["k_ruee", "k_roues", "k_pluie"],
		["k_film", "k_faisceaux", "k_roues", "k_ruee"],
		["k_seisme", "k_eventail", "k_fauche", "k_lance", "k_pluie"]][act - 1]


func line(n: String) -> String:
	return {"k_sbires": "", "k_devoile": "", "k_ruee": "JE N'AI PLUS LE TEMPS !", "k_roues": "LES ROUAGES TOURNENT !", "k_pluie": "L'HEURE TOMBE !", "k_film": "REGARDE-TOI FRAPPER !",
		"k_faisceaux": "LUMIÈRE !", "k_seisme": "LE CŒUR BAT !", "k_eventail": "TOUTES LES HEURES À LA FOIS !", "k_fauche": "MINUIT !", "k_lance": "HORS DE MA SALLE !"}.get(n, "")


## Il se dévoile d'abord ; puis il appelle du renfort quand il est seul
func tick(p: Fighter) -> bool:
	if not shown:
		if p == null:
			return false
		shown = true
		said = true
		if "--sansintro" in OS.get_cmdline_user_args() or e.has_meta("jauge"):
			return false
		_stage()
		return true
	crew = crew.filter(func(q): return is_instance_valid(q) and q.hp > 0)
	if crew_cd <= 0 and e.hp > 0 and not e.entering:
		crew_cd = [780, 660, 540][act - 1]
		return _go("k_sbires", ["FIGURANTS, EN SCÈNE !", "TOUTE L'ÉQUIPE, AVEC MOI !", "MACHINES, DÉFENDEZ LE CŒUR !"][act - 1])
	return super(p)


## Presque aucun répit entre deux coups
func _done(cd0: int, cd1: int, rest: int, dizzy := 0) -> void:
	super(roundi(cd0 * 0.72), roundi(cd1 * 0.72), roundi(rest * 0.7), roundi(dizzy * 0.8))


# ------------------------------------------------------------------ le dévoilement
func _stage() -> void:
	var mid := 0.0
	for h in _heroes():
		mid += h.gx / _heroes().size()
	var b := _band()
	e.entering = false
	e.gx = G.arena_l + (430.0 if mid < (G.arena_l + G.arena_r) * 0.5 else G.GAME_W - 430.0)
	e.gy = b.x + 34.0
	_go("k_devoile", "")
	e.facing = 1 if mid >= e.gx else -1
	unveil = 1
	e.z_index = 4
	G.game.hud.visible = false
	for h in _heroes():
		h.running = false
	Audio.stop_music(0.6)


func zoom_k() -> float:
	var u := float(unveil)
	return 1.0 + 0.42 * smoothstep(0.0, REVEAL, u) * (1.0 - smoothstep(UNVEIL - 50.0, UNVEIL, u)) + 0.10 * exp(-absf(u - REVEAL) * 0.12)


## Noir ; un projecteur s'allume dans son dos et compte 3, 2, 1 ; la lumière se fait, il ouvre les bras.
func _unveil_spec() -> void:
	unveil = e.spec_t
	e.invuln = maxi(e.invuln, 2)
	if G.game.kairos.seuil_next and unveil > 40 and unveil < UNVEIL - 50:
		e.spec_t = UNVEIL - 50 if unveil > REVEAL else REVEAL - 1       # attaque : on passe
	G.game.kairos.seuil_next = false
	var u := unveil
	for h in _heroes():
		if h.state in [G.ST.IDLE, G.ST.WALK]:
			h.vx = 0.0
			h.facing = 1 if e.gx >= h.gx else -1
	e.self_modulate = Color(0.03, 0.02, 0.05) if u < REVEAL else Color.WHITE
	if u < REVEAL:
		e.pose = _frame("heart", 9)
		if u > 26 and (u - 34) % (LEADER / 2) == 0:
			Audio.cue("tick", 2.0, 0.0)
		if u == 30:
			Audio.cue("reload", 0.0, 0.0)
	elif u < REVEAL + 70:
		e.pose = _frame("conduct", 4 + (u - REVEAL) / 7)
	elif u < UNVEIL - 46:
		e.pose = _frame("raise", mini(9, (u - REVEAL - 70) / 5))
	else:
		e.pose = _frame("raise", 9 + (u - UNVEIL + 46) / 9)
	if u == REVEAL:
		G.super_flash = 14
		G.shake = 14.0
		Audio.cue("gong", 5.0, 0.0)
		Audio.music("boss01", 0.6)
		_ring_fx()
	if u == REVEAL + 104:
		G.shake = maxf(G.shake, 8.0)
		Audio.cue("metal_hit", 2.0)
		_ring_fx()
	if u == UNVEIL - 50:
		G.game.hud.visible = true
	if u == UNVEIL - 4:                                  # la caméra est revenue : la phrase tient en entier
		G.game.fx_text(G.game.cam_x + 320.0, e.gy, 120, hello, EMBER, true)
	e.hp = maxi(1, roundi(e.hp_max * clampf((u - UNVEIL + 48) / 40.0, 0.0, 1.0)))
	if u >= UNVEIL:
		e.hp = e.hp_max if not "--low" in OS.get_cmdline_user_args() else 12
		_end_unveil()
		_done(40, 70, 20)


func _ring_fx() -> void:
	for i in 3:
		var fx: Fx = G.game._fx("ring", e.gx, e.gy, 2.0, 40 + i * 14)
		if fx != null:
			fx.size = 300.0
			fx.col = EMBER


func _end_unveil() -> void:
	if unveil <= 0:
		return
	unveil = 0
	if is_instance_valid(e):
		e.z_index = 0
		e.self_modulate = Color.WHITE
	if G.game != null and is_instance_valid(G.game.hud):
		G.game.hud.visible = true


func _exit_tree() -> void:
	_end_unveil()
	super()


# ------------------------------------------------------------------ les sbires
func _crew_spec() -> void:
	e.pose = _frame("conduct" if act < 3 else "raise", e.spec_t / 6)
	e.invuln = maxi(e.invuln, 1) if e.spec_t < 50 else e.invuln
	if e.spec_t == 14:
		Audio.cue("reload", 0.0, 0.0)
		var l: Array = CREW[act - 1].duplicate()
		if _heroes().size() > 2:
			l.append("extra")
		var b := _band()
		for i in l.size():
			var x: float = clampf(e.gx + (1 if i % 2 == 0 else -1) * (110.0 + (i / 2) * 90.0), G.arena_l + 60.0, G.arena_r - 60.0)
			calls.append({"x": x, "y": lerpf(b.x + 14.0, b.y - 12.0, fposmod(0.3 + i * 0.41, 1.0)), "t": -i * 8, "k": l[i]})
	if e.spec_t > 74:
		_done(90, 130, 30)


func _calls_tick() -> void:
	for c in calls:
		c.t += 1
		if c.t == 34:
			var q := Enemy.new()
			q.setup(c.k)
			q.hp = roundi(q.hp * 0.7 * (1.0 + 0.3 * (_heroes().size() - 1)))
			q.hp_max = q.hp
			q.gx = c.x
			q.gy = c.y
			q.entering = false
			q.attack_cd = 45
			q.facing = 1 if G.game.player.gx >= c.x else -1
			G.game.world.add_child(q)
			crew.append(q)
			Audio.cue("select", 0.0, 0.0)
			for i in 5:
				var sm: Fx = G.game._fx("smoke", c.x + randf_range(-16, 16), c.y + 1, randf_range(0, 60), 26)
				sm.size = 14.0
	calls = calls.filter(func(c): return c.t < 60)


## Lui tombé, le film s'arrête : ses figurants s'effondrent
func _physics_process(dt: float) -> void:
	if crew.is_empty() and unveil == 0 and G.game != null and G.game.ultra_t <= 0:
		crew_cd -= 1
	if (not is_instance_valid(e) or e.hp <= 0) and not crew.is_empty():
		for q in crew:
			if is_instance_valid(q) and q.hp > 0:
				q.hp = 0
				q.token_release()
				q.state = G.ST.KNOCKDOWN
				q.timer = 20
				G.game.fx_dust(q.gx, q.gy)
		crew.clear()
	super(dt)


func pick(_p: Fighter) -> String:
	if e.kind == "marius2":
		return "e_kfist" if randf() < 0.45 else "e_klance"
	var r := randf()
	return "e_kthrust" if r < 0.45 else "e_kswing" if r < 0.75 else "e_krise"


func _frame(n: String, i: int) -> Array:
	return [n, clampi(i, 0, int(Enemy._anims[e.kind][n].frames) - 1)]


func _loop(n: String, i: int) -> Array:
	return [n, i % int(Enemy._anims[e.kind][n].frames)]


## Sa cuirasse de laiton : hors des moments où le cœur s'ouvre, les coups ne font que l'écailler
func filter_hit(m: Dictionary) -> Dictionary:
	if open_t > 0:
		return m
	m = m.duplicate()
	m["dmg"] = maxi(1, roundi(int(m.dmg) * (0.35 if e.kind == "marius2" else 0.7)))
	return m


func _open(n: int) -> void:
	open_t = n
	Audio.cue("metal_hit", 0.0)
	_say(tired if e.kind == "marius2" else "IL REPREND SON SOUFFLE !")


func _echo_tick() -> void:
	open_t = maxi(0, open_t - 1)
	_calls_tick()
	_rain_tick()
	# le film de chaque héros, image par image
	for p in _heroes():
		if not reel.has(p):
			reel[p] = []
		var hot: bool = p.state == G.ST.ATTACK and p.move != null and p.mframe > p.move.startup and p.mframe <= p.move.startup + p.move.active
		reel[p].push_back({"fr": p.current_frame(), "x": p.gx, "y": p.gy, "z": p.gz, "f": p.facing, "hb": p.move.hb if hot else null})
		if reel[p].size() > FILM:
			reel[p].pop_front()
	for w in play:
		w.i += 1
		if w.i >= 0 and w.i < w.l.size():
			var h: Dictionary = w.l[w.i]
			w.n.position = Vector2(roundf(h.x), roundf(h.y) + 0.5)
			if h.hb != null:
				_strike(h.x, h.y, h.z, h.f, "e_kecho", h.hb, w.hits)
			else:
				w.hits.clear()
		w.n.queue_redraw()
		if w.i >= w.l.size():
			w.n.queue_free()
	play = play.filter(func(w): return w.i < w.l.size())
	for s in spots:
		s.t += 1
		if s.t > 0:
			s.x += s.v
			s.y += s.vy
			var b := _band()
			if s.y < b.x + 12.0 or s.y > b.y - 10.0:
				s.vy = -s.vy
			_smite(func(p): return p.gz < 90.0 and Vector2((p.gx - s.x) / 34.0, (p.gy - s.y) / 14.0).length() < 1.0, "e_kbeam", s.x)
	spots = spots.filter(func(s): return s.x > G.arena_l - 60.0 and s.x < G.arena_r + 60.0)


func _clear_waves() -> void:
	super()
	for w in play:
		if is_instance_valid(w.n):
			w.n.queue_free()
	play.clear()
	spots.clear()
	calls.clear()
	rain.clear()


## Le marteau de poing : l'onde part du point d'impact
func _waves_tick() -> void:
	super()
	if e.state == G.ST.ATTACK and e.move != null and e.move.name == "e_kfist" and e.mframe == e.move.startup + 1 and e.hitstop <= 0:
		_ring(e.gx + e.facing * 60.0, e.gy)
		_boom()


func spec_tick(p: Fighter) -> void:
	match e.spec:
		"k_devoile": _unveil_spec()
		"k_sbires": _crew_spec()
		"k_ruee": _dash_spec(p, "run", "e_krun", [5, 7, 7][act - 1], 11.2)
		"k_lance": _dash_spec(p, "run", "e_klancerun", 7, 10.0)
		"k_roues": _gear_spec(p)
		"k_pluie": _rain_spec()
		"k_film": _film_spec(p)
		"k_faisceaux": _spot_spec()
		"k_seisme": _slam_spec(p)
		"k_eventail": _fan_spec(p)
		"k_fauche": _reap_spec(p)
		"r_jauge": _gauge_spec()


# ------------------------------------------------------------------ attaques
func _dash_spec(p: Fighter, an: String, mv: String, runs: int, v: float) -> void:
	var wind: int = [30, 24, 26][act - 1]
	if e.spec_n % 2 == 0:
		if e.spec_t == 1:
			var b := _band()
			e.set_meta("lane", clampf(p.gy if p != null else e.gy, b.x + 6.0, b.y - 4.0))
			_face(p)
			e._hazard().lane(float(e.get_meta("lane")), e.facing, wind, e)
		e.gy = lerpf(e.gy, float(e.get_meta("lane", e.gy)), 0.16)
		e.pose = _frame("attack", mini(2 if act < 3 else 5, e.spec_t / 7))
		if e.spec_t >= wind:
			e.spec_n += 1
			e.spec_t = 0
			e.spec_hit.clear()
			Audio.cue("slide", 0.0)
			Audio.cue("sword", -2.0)
		return
	e.pose = _loop(an, e.spec_t / 2)
	e.gx += e.facing * v
	e.invuln = maxi(e.invuln, 2)
	if e.spec_t % 3 == 0:
		G.game.fx_dust(e.gx - e.facing * 18.0, e.gy)
	_strike(e.gx, e.gy, 0.0, e.facing, mv, null, e.spec_hit)
	if act == 3 and e.spec_t % 12 == 6:
		_needle(e.gx - e.facing * 40.0, e.gy, 40)
	var out: bool = e.gx < G.arena_l + 50.0 if e.facing < 0 else e.gx > G.arena_r - 50.0
	if not out and e.spec_t < 80:
		return
	e.invuln = 0
	if act == 3:
		_boom(8.0)
		_ring(e.gx, e.gy)
	if e.spec_n < runs:
		e.spec_n += 1
		e.spec_t = 0
	else:
		_open(84)
		_done(200, 270, 60, 84)


func _needle(x: float, y: float, wait: int) -> void:
	var b := _band()
	Seance.spawn("hand", e, clampf(x, G.arena_l + 20.0, G.arena_r - 20.0), clampf(y, b.x + 5.0, b.y - 5.0)).wait = wait


## Roues dentées : une droite, puis deux qui rebondissent sur les bords du sol
func _gear_spec(p: Fighter) -> void:
	var gap := 42 if act == 1 else 34
	var n := 5 if act == 1 else 7
	var u := (e.spec_t - 1) % gap
	if e.spec_n >= n:
		e.pose = _frame("throw", 10 + u / 6)
		if u > 26:
			_open(60)
			_done(200, 270, 50, 60)
		return
	if u == 0:
		_face(p)
	e.pose = _frame("throw", u * 14 / gap)
	if p != null and u < 14:
		e.gy = move_toward(e.gy, p.gy, 1.6)
	if u == 18:
		Audio.cue("metal_hit", -2.0)
		for v in ([0.0] if e.spec_n % 2 == 0 else [-1.3, 1.3]):
			var g := Seance.spawn("gear", e, e.gx + e.facing * 34.0, e.gy)
			g.vy = v
			g.wait = 10
	if u == gap - 1:
		e.spec_n += 1


func _rain_spec() -> void:
	var gap: int = [13, 11, 9][act - 1]
	var n: int = [16, 20, 26][act - 1]
	var stop := 26 + n * gap
	e.pose = _frame("raise", mini(9, e.spec_t / 4)) if e.spec_t < stop else _frame("raise", 9 + (e.spec_t - stop) / 6)
	if e.spec_t == 22:
		gold_t = 5
		Audio.cue("metal", 1.0)
	if e.spec_t == 26:
		rain = [n, gap, 0]
	if e.spec_t > stop + 40:
		_open(76)
		_done(200, 260, 50, 76)


## La pluie tombe jusqu'au bout, même si on l'interrompt
func _rain_tick() -> void:
	if rain.is_empty() or e.hp <= 0 or unveil > 0:
		rain.clear()
		return
	if int(rain[2]) % int(rain[1]) == 0:
		var i := int(rain[2]) / int(rain[1])
		var h := _heroes()
		if i >= int(rain[0]):
			rain.clear()
			return
		if not h.is_empty():
			var q: Fighter = h[i % h.size()]
			if i % 2 == 0:
				_needle(q.gx, q.gy, 40)
			else:
				_needle(q.gx + randf_range(50.0, 190.0) * (1 if randf() < 0.5 else -1), _lane(randi() % 3), 40)
	rain[2] = int(rain[2]) + 1


## Il repasse le film : chaque héros se voit rejouer ses dernières secondes, et ses coups le frappent
func _film_spec(p: Fighter) -> void:
	e.pose = _frame("conduct", e.spec_t / 6) if e.spec_t < 72 else _frame("conduct", 6 + (e.spec_t / 7) % 6)
	if e.spec_t == 1:
		_face(p)
	if e.spec_t in [30, 30 + FILM + 30]:
		gold_t = 8
		Audio.cue("reload", 0.0, 0.0)
		for h in _heroes():
			var n := Node2D.new()
			n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			var w := {"n": n, "p": h, "l": reel.get(h, []).duplicate(), "i": -LAG, "hits": {}}
			n.draw.connect(_draw_film.bind(w))
			G.game.world.add_child(n)
			play.append(w)
			if not w.l.is_empty():
				n.position = Vector2(w.l[0].x, w.l[0].y)
	if e.spec_t > 60 + FILM * 2 + LAG + 20:
		_open(80)
		_done(200, 260, 50, 80)


func _draw_film(w: Dictionary) -> void:
	if not is_instance_valid(w.p) or w.l.is_empty():
		return
	var h: Dictionary = w.l[clampi(w.i, 0, w.l.size() - 1)]
	var a: Dictionary = w.p.anims[h.fr[0]]
	var k: float = w.p.vis_scale * float(a.get("scale", 1.0))
	var c := Color(1.5, 1.05, 0.55, 0.85) if w.i >= 0 else Color(1.3, 1.0, 0.7, 0.35 + 0.3 * absf(sin(w.i * 0.5)))
	var r := float(a.get("res", 1))
	var n: Node2D = w.n
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
	n.draw_circle(Vector2.ZERO, 15.0, Color(1.0, 0.6, 0.2, 0.35))
	n.draw_set_transform(Vector2(0, -roundf(h.z)), 0.0, Vector2(h.f * k, k))
	var i: int = h.fr[1]
	if a.has("t"):
		var q: Array = a.t
		var j := i * 6
		n.draw_texture_rect_region(a.tex, Rect2(-float(a.origin[0]) + q[j + 4] / r, -float(a.origin[1]) + q[j + 5] / r, q[j + 2] / r, q[j + 3] / r), Rect2(q[j], q[j + 1], q[j + 2], q[j + 3]), c)
	else:
		n.draw_texture_rect_region(a.tex, Rect2(-float(a.origin[0]), -float(a.origin[1]), a.w, a.h), w.p.src_rect(a, i), c)
	n.draw_set_transform(Vector2.ZERO)
	# rayures de pellicule
	for q in 3:
		var x := -26.0 + fposmod(q * 23.0 + t * 3.1, 52.0)
		n.draw_line(Vector2(x, -h.z - 92.0), Vector2(x, 0.0 - h.z), Color(1.0, 0.95, 0.8, 0.25), 1.0)


## Les faisceaux des projecteurs balaient la salle : on passe entre deux
func _spot_spec() -> void:
	const GAP := 40
	const N := 7
	e.pose = _frame("conduct", 6 + (e.spec_t / 6) % 6) if e.spec_t > 36 else _frame("conduct", e.spec_t / 6)
	e.invuln = maxi(e.invuln, 1) if e.spec_t < 20 else e.invuln
	if e.spec_t >= 20 and (e.spec_t - 20) % GAP == 0 and (e.spec_t - 20) / GAP < N:
		var i := (e.spec_t - 20) / GAP
		var f := 1 if i % 2 == 0 else -1
		var safe := randi() % 3
		for l in 3:
			if l != safe:
				spots.append({"x": G.arena_l + 30.0 if f > 0 else G.arena_r - 30.0, "y": _lane(l), "v": f * 5.0, "vy": 0.0, "t": -30, "wait": 30})
		Audio.cue("select", -2.0, 0.0)
	if e.spec_t > 20 + GAP * N + 90:
		_open(80)
		_done(200, 260, 50, 80)


## Le Pendule bat : trois coups de poing, une onde à chacun, des aiguilles entre les deux
func _slam_spec(p: Fighter) -> void:
	const GAP := 58
	var u := (e.spec_t - 1) % GAP
	if e.spec_n >= 4:
		e.pose = _frame("slam", 11 + u / 7)
		if u > 26:
			_open(96)
			_done(170, 230, 50, 96)
		return
	if u == 0:
		_face(p)
	if u < 28:
		e.pose = _frame("slam", u / 4)
		if p != null and u < 20:
			e.gx = move_toward(e.gx, p.gx - e.facing * 74.0, 3.4)
			e.gy = move_toward(e.gy, p.gy, 1.7)
		return
	e.pose = _frame("slam", 7 + (u - 28) / 5)
	if u == 28:
		_boom(9.0)
		var x := e.gx + e.facing * 60.0
		_smite(func(q): return q.gz < 60.0 and Vector2((q.gx - x) / 60.0, (q.gy - e.gy) / 22.0).length() < 1.0, "e_kfist", e.gx)
		_ring(x, e.gy, 4.6)
		for s in [-1, 1]:
			for i in 3:
				_needle(x + s * (90.0 + i * 80.0), _lane((i + e.spec_n) % 3), 40 + i * 8)
	if u == GAP - 1:
		e.spec_n += 1


## Éventail : des aiguilles se plantent en rayons autour de lui, deux fois, décalées
func _fan_spec(p: Fighter) -> void:
	const GAP := 76
	var u := (e.spec_t - 1) % GAP
	if e.spec_n >= 3:
		e.pose = _frame("fan", 13 + u / 8)
		if u > 26:
			_open(90)
			_done(170, 230, 50, 90)
		return
	if u == 0:
		_face(p)
	e.pose = _frame("fan", u / 6)
	if u == 24:
		gold_t = 4
		Audio.cue("metal", 1.0)
		var n := 9
		for i in n:
			var a := TAU * (i + 0.5 * (e.spec_n % 2)) / n
			for r in 3:
				var q := Vector2(e.gx + cos(a) * (70.0 + r * 78.0), e.gy + sin(a) * (70.0 + r * 78.0) * FLAT)
				var b := _band()
				if q.x > G.arena_l + 12.0 and q.x < G.arena_r - 12.0 and q.y > b.x + 4.0 and q.y < b.y - 2.0:
					_needle(q.x, q.y, 34 + r * 9)
	if u == GAP - 1:
		e.spec_n += 1


## Grande fauche : il traverse la salle en ramenant la lance au ras du sol ; on saute
func _reap_spec(p: Fighter) -> void:
	const GAP := 54
	var u := (e.spec_t - 1) % GAP
	if e.spec_n >= 4:
		e.pose = _frame("sweep", 9 + u / 8)
		if u > 26:
			_open(90)
			_done(170, 230, 50, 90)
		return
	if u == 0:
		_face(p)
		e.spec_hit.clear()
	if u < 26:
		e.pose = _frame("sweep", u / 6)
		if p != null:
			e.gx = move_toward(e.gx, p.gx - e.facing * 96.0, 4.4)
			e.gy = move_toward(e.gy, p.gy, 2.2)
		return
	e.pose = _frame("sweep", 5 + (u - 26) / 5)
	if u == 26:
		Audio.cue("slide", 1.0)
		G.shake = maxf(G.shake, 3.0)
	if u < 36:
		_strike(e.gx, e.gy, 0.0, e.facing, "e_klance", [-40.0, 176.0, 0.0, 26.0], e.spec_hit)
	if u == GAP - 1:
		e.spec_n += 1


# ------------------------------------------------------------------ d'une jauge à l'autre
func next_gauge() -> void:
	super()
	open_t = 0
	e.kind = "marius"
	_say(["", "TU NE ME LA REPRENDRAS PAS !", "JE LA REVERRAI… QUOI QU'IL EN COÛTE !"][act - 1])


func _gauge_spec() -> void:
	var turn := act == 3
	var last := 160 if turn else 110
	e.invuln = maxi(e.invuln, 2)
	if turn and e.spec_t < 90:
		# il pose la main sur le cœur de la machine : elle le prend
		e.pose = _frame("heart", e.spec_t / 9)
		if e.spec_t > 40:
			G.shake = maxf(G.shake, 3.0)
			if e.spec_t % 8 == 0:
				G.game.fx_spark(e.gx, e.gy + 1, 60.0, true, e)
	elif turn:
		if e.spec_t == 90:
			gold_t = 16
			_boom(12.0)
			_ring(e.gx, e.gy, 6.0)
			e._set_kind("marius2")
			e.reach = 128.0
			e.atk_move = "e_klance"
			e.body_w = 40.0 * e.vis_scale
			e.body_h = 104.0 * e.vis_scale
		e.pose = _frame("raise", (e.spec_t - 90) / 5)
	else:
		e.pose = _frame("raise", mini(9, e.spec_t / 5)) if e.spec_t < 78 else _frame("raise", 9 + (e.spec_t - 78) / 5)
	if e.spec_t == 6:
		for i in 3:
			var fx: Fx = G.game._fx("ring", e.gx, e.gy, 2.0, 40 + i * 14)
			if fx != null:
				fx.size = 300.0
				fx.col = EMBER
		for p in _heroes():
			if p.gz < 60.0 and p.invuln <= 0:
				p.vx = signf(p.gx - e.gx) * 7.0
	if e.spec_t == (94 if turn else 24):
		G.game.fx_text(G.game.cam_x + 320.0, e.gy, 140, "%s · %s" % [["", "II", "III"][act - 1], NAMES[act - 1]], EMBER, true)
	e.hp = maxi(1, roundi(e.hp_max * clampf((e.spec_t - 20) / (last - 40.0), 0.0, 1.0)))
	if e.spec_t == last - 40:
		var b := _band()
		if turn:
			pend_t = 0
			pend_lane = b.x + 40.0
			pend_goal = pend_lane
		var pk := Pickup.new()
		pk.setup("chicken", G.arena_l + (110.0 if e.gx > (G.arena_l + G.arena_r) * 0.5 else G.GAME_W - 110.0), b.y - 20.0)
		G.game.world.add_child(pk)
	if e.spec_t >= last:
		e.hp = e.hp_max if not "--low" in OS.get_cmdline_user_args() else 12
		_done(40, 70, 20)


## Banc d'essai : le robot quitte les faisceaux et se rapproche quand le cœur est ouvert
func bot(p: Player, h: Dictionary) -> void:
	super(p, h)
	for s in spots:
		if absf(s.x - p.gx) < 120.0 and absf(s.y - p.gy) < 18.0:
			h.down = s.y < p.gy
			h.up = not h.down


# ------------------------------------------------------------------ dessin
func _draw_ground() -> void:
	super()
	if not is_instance_valid(e):
		return
	for s in spots:
		var c := Vector2(s.x, s.y)
		if s.t <= 0:
			ground.draw_rect(Rect2(G.arena_l, s.y - 12.0, G.arena_r - G.arena_l, 24.0), Color(1.0, 0.5, 0.25, 0.10 + 0.12 * absf(sin(s.t * 0.3))))
			for i in 7:
				var ax: float = G.arena_l + 60.0 + i * 90.0 + signf(s.v) * (s.t + 30) * 1.2
				var f := signf(s.v)
				ground.draw_polyline(PackedVector2Array([Vector2(ax - f * 8.0, s.y - 6.0), Vector2(ax, s.y), Vector2(ax - f * 8.0, s.y + 6.0)]), Color(1.0, 0.9, 0.6, 0.8), 2.0)
		else:
			_ell(ground, c, Vector2(42.0, 17.0), Color(1.0, 0.96, 0.75, 0.35))
			_ell(ground, c, Vector2(34.0, 14.0), Color(1.0, 0.98, 0.85, 0.75))


## Rai de projecteur tombé des cintres
func _shaft(x: float, y: float, w: float, a: float) -> void:
	var y0: float = G.game.cam_y - 30.0
	draw_polygon(PackedVector2Array([Vector2(x - w * 0.18, y0), Vector2(x + w * 0.18, y0), Vector2(x + w, y), Vector2(x, y + w * 0.3), Vector2(x - w, y)]),
		PackedColorArray([Color(1, 0.97, 0.82, a), Color(1, 0.97, 0.82, a), Color(1, 0.93, 0.7, a * 0.4), Color(1, 0.93, 0.7, a * 0.4), Color(1, 0.93, 0.7, a * 0.4)]))
	_ell(self, Vector2(x, y), Vector2(w, w * 0.3), Color(1.0, 0.95, 0.75, a * 0.7))


func _draw_unveil() -> void:
	var u := float(unveil)
	var dark := smoothstep(0.0, 28.0, u) * (1.0 - 0.45 * smoothstep(REVEAL, REVEAL + 12.0, u)) * (1.0 - smoothstep(UNVEIL - 50.0, UNVEIL - 8.0, u))
	var cx: float = G.game.cam_x
	var cy: float = G.game.cam_y
	draw_rect(Rect2(cx - 40.0, cy - 40.0, G.GAME_W + 80.0, G.GAME_H + 80.0), Color(0.01, 0.0, 0.03, 0.94 * dark))
	var on := u > 30.0 and (u > 44.0 or int(u) % 4 < 2)
	var o := Vector2(e.gx, e.gy - 92.0)
	if on and u < REVEAL + 40.0:
		# l'amorce du film : cercles, croix, volet qui tourne, chiffre
		var k := 1.0 - smoothstep(REVEAL, REVEAL + 40.0, u)
		var grow := 1.0 + maxf(0.0, u - REVEAL) * 0.06
		var r := 88.0 * grow
		var c := Color(1.0, 0.94, 0.76)
		draw_circle(o, r * 1.12, Color(c, 0.16 * k))
		draw_circle(o, r, Color(c, 0.62 * k))
		if u < REVEAL:
			var at := fposmod(u - 34.0, LEADER) / LEADER
			var pts := PackedVector2Array([o])
			for i in 25:
				pts.append(o + Vector2.from_angle(-PI * 0.5 + TAU * at * i / 24.0) * r)
			if at > 0.02:
				draw_colored_polygon(pts, Color(0.35, 0.22, 0.12, 0.42))
			var n := str(clampi(3 - int((u - 34.0) / LEADER), 1, 3))
			var f := ThemeDB.fallback_font
			for q in [-1, 1]:                              # le chiffre de part et d'autre de sa silhouette
				draw_string(f, o + Vector2(q * 56.0 - 20.0, 14.0), n, HORIZONTAL_ALIGNMENT_CENTER, 40, 40, Color(0.12, 0.06, 0.04, 0.9))
		for q in [0.72, 0.97]:
			draw_arc(o, r * q, 0, TAU, 48, Color(0.15, 0.08, 0.05, 0.7 * k), 2.0)
		draw_line(o - Vector2(r, 0), o + Vector2(r, 0), Color(0.15, 0.08, 0.05, 0.45 * k), 1.0)
		draw_line(o - Vector2(0, r), o + Vector2(0, r), Color(0.15, 0.08, 0.05, 0.45 * k), 1.0)
	if on:
		_shaft(e.gx, e.gy, 62.0, 0.30 * (1.0 - smoothstep(UNVEIL - 60.0, UNVEIL - 10.0, u)))
	for i in 26:                                       # poussière dans la lumière
		var q := Vector2(e.gx + sin(i * 2.4 + u * 0.012) * (20.0 + (i % 5) * 11.0), e.gy - fposmod(i * 37.0 + u * 0.35, 210.0))
		draw_circle(q, 0.8 + (i % 3) * 0.4, Color(1.0, 0.95, 0.75, 0.6 * dark))
	# son nom
	var z := zoom_k()
	var side := -1.0 if e.gx - cx > G.GAME_W * 0.5 else 1.0          # du côté libre, jamais sur lui
	var mid := Vector2(e.gx + side * 158.0, cy + 190.0 + (262.0 - 190.0) / z)
	var ta := smoothstep(REVEAL + 16.0, REVEAL + 34.0, u) * (1.0 - smoothstep(UNVEIL - 62.0, UNVEIL - 46.0, u))
	if ta > 0.0:
		var f := ThemeDB.fallback_font
		var wide := 122.0 * smoothstep(REVEAL + 12.0, REVEAL + 44.0, u)
		draw_rect(Rect2(mid.x - wide, mid.y - 27.0, wide * 2.0, 50.0), Color(0.02, 0.0, 0.02, 0.72 * ta))
		for y in [-27.0, 23.0]:
			draw_line(Vector2(mid.x - wide, mid.y + y), Vector2(mid.x + wide, mid.y + y), Color(1.0, 0.72, 0.3, ta), 1.5)
		draw_string_outline(f, mid + Vector2(-210, 4), "M A R I U S   K A I R O S", HORIZONTAL_ALIGNMENT_CENTER, 420, 20, 5, Color(0.1, 0.03, 0.02, ta))
		draw_string(f, mid + Vector2(-210, 4), "M A R I U S   K A I R O S", HORIZONTAL_ALIGNMENT_CENTER, 420, 20, Color(1.0, 0.86, 0.5, ta))
		draw_string(f, mid + Vector2(-210, 17), "VINGT ANS PLUS TÔT", HORIZONTAL_ALIGNMENT_CENTER, 420, 10, Color(0.6, 1.0, 0.95, ta))


func _draw() -> void:
	super()
	if not is_instance_valid(e):
		return
	if unveil > 0:
		_draw_unveil()
	for c in calls:
		if c.t > 0:
			_shaft(c.x, c.y, 30.0, 0.55 * clampf(c.t / 8.0, 0.0, 1.0) * clampf((60 - c.t) / 20.0, 0.0, 1.0))
	for s in spots:
		if s.t > 0:
			var x: float = G.arena_l + 320.0 + (s.x - G.arena_l - 320.0) * 0.55
			var y: float = G.game.cam_y - 10.0
			draw_polygon(PackedVector2Array([Vector2(x - 4.0, y), Vector2(x + 4.0, y), Vector2(s.x + 34.0, s.y), Vector2(s.x, s.y + 14.0), Vector2(s.x - 34.0, s.y)]),
				PackedColorArray([Color(1, 0.98, 0.85, 0.5), Color(1, 0.98, 0.85, 0.5), Color(1, 0.95, 0.7, 0.16), Color(1, 0.95, 0.7, 0.16), Color(1, 0.95, 0.7, 0.16)]))
	if open_t > 0 and e.hp > 0:
		# le cœur : une lueur qui bat sur sa poitrine
		var k := 0.6 + 0.4 * sin(t * 0.35)
		var o := Vector2(e.gx + e.facing * 4.0, e.gy - e.gz - e.body_h * 0.66)
		for i in 4:
			draw_circle(o, (6.0 + i * 6.0) * (0.8 + 0.3 * k), Color(0.4, 1.0, 0.9, 0.22))
		draw_circle(o, 5.0, Color(0.95, 1.0, 1.0, 0.9))
