class_name Patron
extends Regent
## LE PATRON, l'homme en blanc aperçu tout en haut de la tour : boss final de la Cité Kairos.
## Trois jauges de vie, un jeu différent à chacune :
## 1. LE GANTELET : ruées, salves d'éclats à sauter ou à contourner, bond et onde de choc.
## 2. LES ÉCLATS : pluie de cristaux qui restent plantés puis explosent, ondes à sauter en rythme,
##    frappes éclair, arrêt du temps (seules les bulles protègent).
## 3. LE COLOSSE : il s'enfonce l'Éclat dans la poitrine. Séismes, rayon qui balaie la salle, charges de taureau,
##    cadran à deux aiguilles, sous le balancier ; trois relais : tant qu'il en reste un, il REMBOBINE sa mort (une fois).
## Tout est annoncé avant de frapper.

const EMBER := Color(1.0, 0.62, 0.22)
const FLAT := 0.34               # le sol vu en biais : une onde est une ellipse
const TITLES := ["LE GANTELET", "LES ÉCLATS", "LE COLOSSE"]

var shard_tex: Texture2D
var rings: Array = []            # ondes : {c, r, v, wait}
var shards: Array = []           # cristaux : {n, x, y, t, wait, stay, tilt}
var bolts: Array = []            # éclats tirés : {n, x, y, f, vy, t}
var beam_on := false             # rayon du colosse
var beam_y := 0.0


static func attach_patron(who: Enemy) -> Patron:
	var r := Patron.new()
	r.shard_tex = G.load_texture("res://assets/props/eclat_hd.png")
	r.hello = "VOUS ÊTES MONTÉS JUSQU'ICI. DOMMAGE."
	r.bye = "MON… TEMPS… EST…"
	r.tired = "À BOUT DE SOUFFLE !"
	Regent.setup(r, who)
	return r


func pool() -> Array:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--coups="):
			return a.trim_prefix("--coups=").split(",")      # banc d'essai : ces attaques-là, dans l'ordre
	return [["p_charge", "p_salve", "p_bond"],
		["p_pluie", "p_ondes", "r_eclair", "r_stop", "p_charge"],
		["p_seisme", "p_rayon", "p_taureau", "r_cadran", "p_pluie"]][act - 1]


func line(n: String) -> String:
	return {"p_charge": "ÉCARTEZ-VOUS !", "p_salve": "UN CADEAU DE LA MAISON !", "p_bond": "À VOS PLACES !", "p_pluie": "TOUS CES ÉCLATS SONT À MOI !",
		"p_ondes": "DANSEZ !", "r_eclair": "PARTOUT À LA FOIS !", "r_stop": "LE TEMPS M'OBÉIT !", "p_seisme": "TOUT S'ÉCROULE !",
		"p_rayon": "BRÛLEZ !", "p_taureau": "JE VAIS VOUS ÉCRASER !", "r_cadran": "VOTRE HEURE A SONNÉ !"}.get(n, "")


func holds() -> bool:
	return act < 3


func gauges() -> int:
	return 4 - act


func gauges_max() -> int:
	return 3


func _half() -> bool:
	return false


func pick(p: Fighter) -> String:
	if e.kind == "patron2":
		return "e_pslam"
	var d := absf(p.gx - e.gx)
	if d < 60.0 and randf() < 0.45:
		return "e_pupper"
	return "e_pback" if randf() < 0.35 else "e_ppunch"


## Les pouvoirs repris de la Régente demandent ses poses : voici les siennes
func _frame(n: String, i: int) -> Array:
	var big := e.kind == "patron2"
	match n:
		"stop":
			n = "beam" if big else "order"
			i = mini(i, 7 if big else 11)
		"release":
			i += 11
			n = "beam" if big else "order"
		"rewind":
			n = "hurt"
			i = 2 - i % 3
	return [n, clampi(i, 0, int(Enemy._anims[e.kind][n].frames) - 1)]


# ------------------------------------------------------------------ une image
## Pas d'écho pour lui : on ne garde que le film de ses dernières secondes, pour le rembobinage
func _echo_tick() -> void:
	if e.spec in ["r_rewind", "r_jauge"]:
		return
	hist.push_front({"fr": e._current_frame(), "x": e.gx, "y": e.gy, "z": e.gz, "f": e.facing, "on": false})
	if hist.size() > HIST:
		hist.pop_back()


func _echo() -> Variant:
	return null


func _waves_tick() -> void:
	super()
	_rings_tick()
	_shards_tick()
	_bolts_tick()
	# le marteau du colosse fait trembler le sol
	if e.state == G.ST.ATTACK and e.move != null and e.move.name == "e_pslam" and e.mframe == e.move.startup + 1 and e.hitstop <= 0:
		_ring(e.gx + e.facing * 50.0, e.gy)
		_boom()


func _clear_waves() -> void:
	super()
	for w in shards + bolts:
		if is_instance_valid(w.n):
			w.n.queue_free()
	shards.clear()
	bolts.clear()
	rings.clear()
	beam_on = false


func _exit_tree() -> void:
	_clear_waves()
	super()


func _boom(v := 6.0) -> void:
	G.shake = maxf(G.shake, v)
	Audio.cue("metal", 0.0)
	for i in 3:
		G.game.fx_dust(e.gx + e.facing * 50.0 + (i - 1) * 24.0, e.gy)


# ------------------------------------------------------------------ ondes de choc : on saute par-dessus
func _ring(x: float, y: float, v := 4.2) -> void:
	rings.append({"c": Vector2(x, y), "r": 14.0, "v": v})


func _rings_tick() -> void:
	for w in rings:
		w.r += w.v
		_smite(func(p):
			if p.gz > 10.0:
				return false
			var l := Vector2(p.gx - w.c.x, (p.gy - w.c.y) / FLAT).length()
			return absf(l - w.r) < 9.0, "e_pring", w.c.x)
	rings = rings.filter(func(w): return w.r < 420.0)


# ------------------------------------------------------------------ cristaux qui tombent, restent plantés, explosent
func _shard(x: float, y: float, wait: int, stay := 0) -> void:
	var b := _band()
	var n := Node2D.new()
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var w := {"n": n, "x": clampf(x, G.arena_l + 24.0, G.arena_r - 24.0), "y": clampf(y, b.x + 5.0, b.y - 5.0), "t": -wait, "wait": wait, "stay": stay, "tilt": randf_range(-0.25, 0.25)}
	n.position = Vector2(roundf(w.x), roundf(w.y))
	n.draw.connect(_draw_shard.bind(w))
	G.game.world.add_child(n)
	shards.append(w)


func _shards_tick() -> void:
	for w in shards:
		w.t += 1
		w.n.queue_redraw()
		if w.t == 0:
			G.shake = maxf(G.shake, 2.5)
			Audio.cue("metal_hit", -7.0)
			G.game.fx_dust(w.x, w.y)
			_smite(func(p): return p.gz < 40.0 and Vector2((p.gx - w.x) / 30.0, (p.gy - w.y) / 12.0).length() < 1.0, "e_pshard", w.x)
		elif w.stay > 0 and w.t == w.stay:
			G.shake = maxf(G.shake, 3.0)
			Audio.cue("metal", -6.0)
			var fx: Fx = G.game._fx("ring", w.x, w.y, 2.0, 18)
			if fx != null:
				fx.size = 60.0
				fx.col = EMBER
			_smite(func(p): return p.gz < 34.0 and Vector2((p.gx - w.x) / 50.0, (p.gy - w.y) / 18.0).length() < 1.0, "e_pshard", w.x)
	for w in shards:
		if w.t > w.stay + 14:
			w.n.queue_free()
	shards = shards.filter(func(w): return w.t <= w.stay + 14)


func _draw_shard(w: Dictionary) -> void:
	const SZ := Vector2(17.0, 34.0)
	if w.t < -14:
		return
	var z := maxf(0.0, -w.t / 14.0) * 330.0
	var n: Node2D = w.n
	if w.t <= w.stay:
		var hot: bool = w.stay > 0 and w.t > w.stay - 34 and w.t % 8 < 4
		n.draw_set_transform(Vector2(0, -z + 5.0), w.tilt + PI, Vector2.ONE)
		n.draw_texture_rect(shard_tex, Rect2(-SZ.x * 0.5, 0, SZ.x, SZ.y), false, Color(2.2, 2.0, 1.8) if hot else Color(1.25, 1.2, 1.15))
		n.draw_set_transform(Vector2.ZERO)
		if w.t < 0:
			n.draw_line(Vector2(0, -z - 30.0), Vector2(0, -z - 90.0), Color(EMBER, 0.5), 3.0)
		return
	# il vole en morceaux
	var u: float = (w.t - w.stay) / 14.0
	for i in 7:
		var a := PI + PI * (i + 0.5) / 7.0
		var o := Vector2(cos(a) * 46.0, sin(a) * 44.0) * u + Vector2(0, -8.0 + 34.0 * u * u)
		n.draw_set_transform(o, a + u * 5.0, Vector2.ONE * 0.4 * (1.0 - u * 0.5))
		n.draw_texture_rect(shard_tex, Rect2(-SZ * 0.5, SZ), false, Color(1.6, 1.4, 1.2, 1.0 - u * u))
	n.draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------ éclats tirés par le gantelet
func _bolt(vy: float) -> void:
	var n := Node2D.new()
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var w := {"n": n, "x": e.gx + e.facing * 92.0, "y": e.gy, "f": e.facing, "vy": vy, "t": 0, "dead": false}
	n.position = Vector2(w.x, w.y)
	n.draw.connect(_draw_bolt.bind(w))
	G.game.world.add_child(n)
	bolts.append(w)


func _bolts_tick() -> void:
	for w in bolts:
		w.t += 1
		w.x += w.f * 6.4
		w.y += w.vy
		w.n.position = Vector2(roundf(w.x), roundf(w.y))
		w.n.queue_redraw()
		var hit := [false]
		_smite(func(p):
			var ok: bool = absf(p.gx - w.x) < 18.0 and absf(p.gy - w.y) < 9.0 and p.gz < 46.0
			hit[0] = hit[0] or ok
			return ok, "e_pbolt", w.x - w.f * 20.0)
		var b := _band()
		w.dead = hit[0] or w.x < G.arena_l - 40.0 or w.x > G.arena_r + 40.0 or w.y < b.x - 4.0 or w.y > b.y + 8.0
		if w.dead:
			w.n.queue_free()
	bolts = bolts.filter(func(w): return not w.dead)


func _draw_bolt(w: Dictionary) -> void:
	var n: Node2D = w.n
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
	n.draw_circle(Vector2.ZERO, 11.0, Color(0, 0, 0, 0.35))
	for i in 4:
		n.draw_set_transform(Vector2(-w.f * i * 11.0, -maxf(36.0, 68.0 - (w.t - i * 1.7) * 2.4) + w.vy * i * -1.5), w.f * PI * 0.5, Vector2.ONE * (0.85 - i * 0.12))
		n.draw_texture_rect(shard_tex, Rect2(-8.0, -16.0, 16.0, 32.0), false, Color(1.5, 1.35, 1.2, 1.0 - i * 0.27))
	n.draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------ attaques
func spec_tick(p: Fighter) -> void:
	match e.spec:
		"p_charge": _run_spec(p, false)
		"p_taureau": _run_spec(p, true)
		"p_salve": _salvo_spec(p)
		"p_bond": _jump_spec(p)
		"p_pluie": _crystal_spec()
		"p_ondes": _dance_spec(p)
		"p_seisme": _quake_spec(p)
		"p_rayon": _beam_spec(p)
		"r_jauge": _gauge_spec()
		_: super(p)


func _face(p: Fighter) -> void:
	if p != null:
		e.facing = 1 if p.gx >= e.gx else -1


## Ruée, gantelet en avant ; à la jauge 2 elle sème des cristaux. Le colosse, lui, percute le mur et fait trembler la salle.
func _run_spec(p: Fighter, bull: bool) -> void:
	var wind: int = 30 if bull else [38, 32, 30][act - 1]
	var runs: int = 3 if bull else act + 1
	if e.spec_n % 2 == 0:
		if e.spec_t == 1:
			var b := _band()
			e.set_meta("lane", clampf(p.gy if p != null else e.gy, b.x + 6.0, b.y - 4.0))
			_face(p)
			e._hazard().lane(float(e.get_meta("lane")), e.facing, wind, e)
		e.gy = lerpf(e.gy, float(e.get_meta("lane", e.gy)), 0.16)
		e.pose = _frame("beam", mini(4, e.spec_t / 6)) if bull else _frame("attack", mini(7, e.spec_t / 4))
		if e.spec_t >= wind:
			e.spec_n += 1
			e.spec_t = 0
			e.spec_hit.clear()
			Audio.cue("slide", 0.0)
		return
	e.pose = _frame("walk", e.spec_t / 2 % 12) if bull else _frame("charge", e.spec_t / 3 % 10)
	e.gx += e.facing * (8.6 if bull else 10.0)
	e.invuln = maxi(e.invuln, 2)
	e.ghosts.push_front(Vector2(e.gx - e.facing * 8.0, e.gy))
	if e.ghosts.size() > 4:
		e.ghosts.pop_back()
	if e.spec_t % 3 == 0:
		G.game.fx_dust(e.gx - e.facing * 18.0, e.gy)
	if act > 1 and not bull and e.spec_t % 11 == 5:
		_shard(e.gx - e.facing * 30.0, e.gy, 26, 50)
	_strike(e.gx, e.gy, 0.0, e.facing, "e_pcharge", null, e.spec_hit)
	var out: bool = e.gx < G.arena_l + 50.0 if e.facing < 0 else e.gx > G.arena_r - 50.0
	if not out and e.spec_t < 80:
		return
	e.ghosts.clear()
	e.invuln = 0
	if bull:
		_boom(9.0)
		_ring(e.gx, e.gy)
		for i in 3:
			_shard(G.arena_l + randf_range(60.0, G.GAME_W - 60.0), _lane(i), 44 + i * 8)
	if e.spec_n < runs * 2 - 1:
		e.spec_n += 1
		e.spec_t = 0
	else:
		_done(230, 310, 60, 84 if bull else 70)
		if bull:
			_say("SONNÉ PAR LE MUR !")


## Salve : il arme le poing, chaque direct tire un éclat ; plus tard, trois en éventail
func _salvo_spec(p: Fighter) -> void:
	const GAP := 40
	var u := (e.spec_t - 1) % GAP
	if e.spec_n >= 4:
		e.pose = _frame("attack", 13 + (e.spec_t % GAP) / 5)
		if u > 24:
			_done(220, 290, 50, 54)
		return
	if u == 0:
		_face(p)
	if u < 24:
		if p != null and u < 16:
			var b := _band()
			e.gy = move_toward(e.gy, clampf(p.gy, b.x + 4.0, b.y - 4.0), 1.5)
		e.pose = _frame("attack", u / 3)
		return
	if u == 24:
		Audio.cue("metal_hit", 0.0)
		G.shake = maxf(G.shake, 2.0)
		var fan := e.spec_n % 2 == 1
		for v in ([-0.85, 0.85] if fan else [0.0]):
			_bolt(v)
	e.pose = _frame("attack", 8 + (u - 24) / 4)
	if u == GAP - 1:
		e.spec_n += 1


## Bond : son ombre suit la cible, il s'abat, le sol ondule. Autant de bonds que de jauges entamées, plus un.
func _jump_spec(p: Fighter) -> void:
	const UP := 20
	const HANG := 40
	if e.spec_t <= 18:
		e.pose = _frame("leap", e.spec_t / 4)
		return
	var u := e.spec_t - 18
	if u <= UP + HANG + 10:
		e.invuln = maxi(e.invuln, 2)
	if u == 1:
		_face(p)
		Audio.cue("slide", -2.0)
		G.game.fx_dust(e.gx, e.gy)
	if u <= UP:
		e.gz = 380.0 * pow(float(u) / UP, 1.5)
		e.pose = _frame("leap", 6 + u / 6)
	elif u <= UP + HANG:
		e.gz = 380.0
		if p != null and u < UP + HANG - 14:
			e.gx = lerpf(e.gx, p.gx - e.facing * 48.0, 0.16)
			e.gy = lerpf(e.gy, p.gy, 0.16)
		e.gx = clampf(e.gx, G.arena_l + 40.0, G.arena_r - 40.0)
	elif u <= UP + HANG + 10:
		e.pose = _frame("leap", 10 if u < UP + HANG + 8 else 12)
		e.gz = maxf(0.0, 380.0 * (1.0 - pow(float(u - UP - HANG) / 10.0, 1.4)))
		if u == UP + HANG + 10:
			e.gz = 0.0
			var x := e.gx + e.facing * 48.0
			_boom(8.0)
			_smite(func(q): return q.gz < 40.0 and Vector2((q.gx - x) / 56.0, (q.gy - e.gy) / 20.0).length() < 1.0, "e_pshard", e.gx)
			_ring(x, e.gy)
			e.spec_n += 1
	else:
		var w := u - UP - HANG - 10
		e.invuln = 0
		e.pose = _frame("leap", 12 + w / 5)
		if w > 24 and e.spec_n < 3:
			e.spec_t = 10
		elif w > 40:
			_done(220, 290, 60, 60)


## Le poing levé, il fait pleuvoir les Éclats : un sur le héros, un à côté. Ils restent plantés, clignotent, explosent.
func _crystal_spec() -> void:
	var gap := 16 if act < 3 else 13
	var n := 12
	var stop := 26 + n * gap
	e.pose = _frame("stop", e.spec_t / 3) if e.spec_t < stop else _frame("release", (e.spec_t - stop) / 5)
	if e.spec_t == 22:
		gold_t = 5
		Audio.cue("metal", 1.0)
	if e.spec_t >= 26 and e.spec_t < stop and (e.spec_t - 26) % gap == 0:
		var h := _heroes()
		var i := (e.spec_t - 26) / gap
		if not h.is_empty():
			var q: Fighter = h[i % h.size()]
			if i % 2 == 0:
				_shard(q.gx, q.gy, 42, 60)
			else:
				_shard(q.gx + randf_range(70.0, 170.0) * (1 if randf() < 0.5 else -1), _lane(randi() % 3), 42, 60)
	if e.spec_t > stop + 50:
		_done(200, 260, 50, 70)


## Il martèle le sol en mesure : une onde à chaque coup, de plus en plus vite
func _dance_spec(p: Fighter) -> void:
	const BEATS := [46, 100, 146, 186, 222]
	for i in BEATS.size():
		var u: int = e.spec_t - BEATS[i]
		if u < 14:
			if u == -20:
				_face(p)
			if u == 0:
				_boom(5.0)
				_ring(e.gx + e.facing * 34.0, e.gy, 4.6)
			# le poing remonte, puis s'écrase
			e.pose = _frame("order", clampi(4 + (u + 24) / 4, 0, 8)) if u < -3 else _frame("upper", 4)
			return
	e.pose = _frame("upper", 14)
	if e.spec_t > BEATS[-1] + 30:
		_done(200, 260, 50, 96)
		_say(tired)


## Double marteau : l'onde, et des cristaux qui jaillissent en ligne de part et d'autre
func _quake_spec(p: Fighter) -> void:
	const GAP := 64
	var u := (e.spec_t - 1) % GAP
	if e.spec_n >= 3:
		e.pose = _frame("attack", 13 + u / 6)
		if u > 28:
			_done(190, 250, 50, 84)
		return
	if u == 0:
		_face(p)
	if u < 30:
		e.pose = _frame("attack", u / 5)
		if p != null and u < 20:
			e.gx = move_toward(e.gx, p.gx - e.facing * 70.0, 3.0)
			e.gy = move_toward(e.gy, p.gy, 1.6)
		return
	e.pose = _frame("attack", 7 + (u - 30) / 6)
	if u == 30:
		_boom(9.0)
		var x := e.gx + e.facing * 50.0
		_smite(func(q): return q.gz < 60.0 and Vector2((q.gx - x) / 62.0, (q.gy - e.gy) / 22.0).length() < 1.0, "e_pslam", e.gx)
		_ring(x, e.gy)
		for s in [-1, 1]:
			for i in 4:
				_shard(x + s * (80.0 + i * 74.0), e.gy + (12.0 if (i + e.spec_n) % 2 == 0 else -12.0), 34 + i * 9)
	if u == GAP - 1:
		e.spec_n += 1


## L'Éclat de sa poitrine crache un rayon qui glisse vers le héros : on change de couloir, ou on passe dans son dos
func _beam_spec(p: Fighter) -> void:
	const WIND := 58
	const FIRE := 74
	var u := e.spec_t if e.spec_n == 0 else e.spec_t + 14      # la seconde fois, il vise moins longtemps
	var b := _band()
	if u <= WIND:
		if e.spec_t == 1:
			Audio.cue("metal_hit", 0.0)
			var m := (G.arena_l + G.arena_r) * 0.5
			if p != null:
				e.facing = -e.facing if e.spec_n > 0 else 1 if p.gx > m else -1      # le second tir part du mur d'en face
		var from := G.arena_l + 60.0 if e.facing > 0 else G.arena_r - 60.0
		e.gx = move_toward(e.gx, from, 13.0)
		if p != null and u < WIND - 14:
			e.gy = move_toward(e.gy, clampf(p.gy, b.x + 8.0, b.y - 8.0), 2.0)
		beam_y = e.gy
		e.invuln = maxi(e.invuln, 2)
		e.pose = _frame("walk", e.spec_t / 2 % 12) if absf(e.gx - from) > 2.0 else _frame("beam", mini(4, u / 10))
		return
	if u <= WIND + FIRE:
		beam_on = true
		if u == WIND + 1:
			Audio.cue("metal", 3.0)
			gold_t = 5
		G.shake = maxf(G.shake, 2.5)
		e.pose = _frame("beam", 7 + u / 4 % 4)
		if p != null:
			e.gy = move_toward(e.gy, clampf(p.gy, b.x + 8.0, b.y - 8.0), 0.62)
		beam_y = e.gy
		var x0 := e.gx + e.facing * 24.0
		_smite(func(q): return (q.gx - x0) * e.facing > 0.0 and absf(q.gy - beam_y) < 11.0 and q.gz < 78.0, "e_pbeam", e.gx)
		return
	beam_on = false
	e.pose = _frame("release", (u - WIND - FIRE) / 5)
	if u > WIND + FIRE + 20:
		if e.spec_n == 0:
			e.spec_n = 1
			e.spec_t = 0
		else:
			_done(190, 250, 60, 110)
			_say(tired)


# ------------------------------------------------------------------ d'une jauge à l'autre
func next_gauge() -> void:
	act += 1
	e.spd *= 1.08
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
	_go("r_jauge", ["", "ASSEZ DE POLITESSES.", "PLUS… IL M'EN FAUT PLUS !"][act - 1])
	gold_t = 14
	G.shake = maxf(G.shake, 8.0)
	Audio.cue("metal", 3.0)


## Une onde repousse tout le monde, la barre se remplit, et le combat change de règles.
## À la dernière, il se plante l'Éclat dans la poitrine et devient le colosse.
func _gauge_spec() -> void:
	var turn := act == 3
	var last := 150 if turn else 110
	e.invuln = maxi(e.invuln, 2)
	if not turn:
		e.pose = _frame("stop", e.spec_t / 5) if e.spec_t < 78 else _frame("release", (e.spec_t - 78) / 4)
	elif e.spec_t < 84:
		e.pose = _frame("transform", e.spec_t / 8)
		if e.spec_t > 40:
			G.shake = maxf(G.shake, 3.0)
			e.gx += -1.0 if e.spec_t % 4 < 2 else 1.0
			if e.spec_t % 8 == 0:
				G.game.fx_spark(e.gx, e.gy + 1, 60.0, true, e)
	else:
		if e.spec_t == 84:
			gold_t = 16
			_boom(12.0)
			_ring(e.gx, e.gy, 6.0)
			e._set_kind("patron2")
			hist.clear()                     # le rembobinage ne doit pas rejouer les poses de sa première forme
			e.reach = 78.0
			e.atk_move = "e_pslam"
			e.body_w = 40.0 * e.vis_scale
			e.body_h = 100.0 * e.vis_scale
		e.pose = _frame("beam", (e.spec_t - 84) / 5)
	if e.spec_t == 6:
		for i in 3:
			var fx: Fx = G.game._fx("ring", e.gx, e.gy, 2.0, 40 + i * 14)
			if fx != null:
				fx.size = 300.0
				fx.col = EMBER
		for p in _heroes():
			if p.gz < 60.0 and p.invuln <= 0:
				p.vx = signf(p.gx - e.gx) * 7.0
	if e.spec_t == (88 if turn else 24):
		G.game.fx_text(G.game.cam_x + 320.0, e.gy, 140, "%s · %s" % [["", "II", "III"][act - 1], Txt.t(TITLES[act - 1])], EMBER, true)
	e.hp = maxi(1, roundi(e.hp_max * clampf((e.spec_t - 20) / (last - 40.0), 0.0, 1.0)))
	if e.spec_t % 10 == 0 and e.spec_t < last - 20:
		Audio.cue("metal_hit", -9.0)
	if e.spec_t == last - 40:
		var b := _band()
		if turn:
			_open_relays()
			pend_t = 0
			pend_lane = b.x + 52.0
			pend_goal = pend_lane
			G.game.fx_text(G.game.cam_x + 320.0, e.gy, 100, "BRISE LES RELAIS !", GREEN, true)
		# de quoi tenir : un repas, un seul
		var pk := Pickup.new()
		pk.setup("chicken", G.arena_l + (110.0 if e.gx > (G.arena_l + G.arena_r) * 0.5 else G.GAME_W - 110.0), b.y - 20.0)
		G.game.world.add_child(pk)
	if e.spec_t >= last:
		e.hp = e.hp_max if not "--low" in OS.get_cmdline_user_args() else 12      # banc : jauges presque vides
		_done(40, 70, 20)


## Banc d'essai : le robot saute les ondes et quitte le rayon et les cristaux
func bot(p: Player, h: Dictionary) -> void:
	for w in rings:
		var l := Vector2(p.gx - w.c.x, (p.gy - w.c.y) / FLAT).length()
		if l > w.r and l - w.r < w.v * 9.0 and p.gz <= 0.0:
			h.jump = p.demo_frame % 4 < 2
	if e.spec == "p_rayon" and absf(p.gy - beam_y) < 20.0:
		var b := _band()
		h.up = p.gy > (b.x + b.y) * 0.5
		h.down = not h.up


# ------------------------------------------------------------------ dessin
func _draw_ground() -> void:
	super()
	if not is_instance_valid(e):
		return
	for w in rings:
		var k := clampf(1.0 - w.r / 420.0, 0.0, 1.0)
		# seulement sur le sol : jamais par-dessus le mur du fond
		var top := _band().x - 10.0
		var pts := PackedVector2Array()
		for i in 65:
			var a := PI * 0.5 + TAU * i / 64.0
			var q: Vector2 = w.c + Vector2(cos(a), sin(a) * FLAT) * w.r
			if q.y >= top:
				pts.append(q)
			if q.y < top or i == 64:
				if pts.size() > 1:
					ground.draw_polyline(pts, Color(EMBER, 0.25 + 0.5 * k), 9.0)
					ground.draw_polyline(pts, Color(1.0, 0.95, 0.8, 0.35 + 0.6 * k), 2.5)
				pts.clear()
	for w in shards:
		var c := Vector2(w.x, w.y)
		if w.t < 0:
			var q: float = 1.0 + w.t / float(w.wait)
			_ell(ground, c, Vector2(30.0, 11.0) * (0.35 + 0.65 * q), Color(0, 0, 0, 0.25 + 0.3 * q))
			_ell(ground, c, Vector2(30.0, 11.0), Color(1.0, 0.4, 0.25, 0.9), 1.5)
		elif w.t < w.stay:
			var q: float = float(w.t) / w.stay
			_ell(ground, c, Vector2(50.0, 18.0), Color(1.0, 0.45, 0.2, 0.08 + 0.22 * q))
			_ell(ground, c, Vector2(50.0, 18.0), Color(1.0, 0.5, 0.25, 0.4 + 0.5 * q), 1.5)
	if e.spec == "p_rayon" and not beam_on and e.spec_t < 60:
		var a := 0.12 + 0.16 * absf(sin(e.spec_t * 0.3))
		var x0 := e.gx if e.facing > 0 else G.arena_l
		var x1 := G.arena_r if e.facing > 0 else e.gx
		ground.draw_rect(Rect2(x0, beam_y - 11.0, x1 - x0, 22.0), Color(1.0, 0.35, 0.2, a))
		for s in [-11.0, 11.0]:
			ground.draw_line(Vector2(x0, beam_y + s), Vector2(x1, beam_y + s), Color(1.0, 0.5, 0.25, 0.8), 1.0)
	elif beam_on:
		var x1 := G.arena_r if e.facing > 0 else G.arena_l
		ground.draw_rect(Rect2(minf(e.gx, x1), beam_y - 11.0, absf(x1 - e.gx), 22.0), Color(1.0, 0.6, 0.25, 0.4))


func _draw() -> void:
	super()
	if not is_instance_valid(e) or not beam_on:
		return
	var o := Vector2(e.gx + e.facing * 29.0 * e.vis_scale, beam_y - 87.0 * e.vis_scale)      # le cristal de sa poitrine
	var end := G.arena_r + 30.0 if e.facing > 0 else G.arena_l - 30.0
	var f := 1.0 + 0.16 * sin(t * 0.9)
	for k in [[17.0, Color(1.0, 0.35, 0.1, 0.30)], [11.0, Color(1.0, 0.6, 0.15, 0.6)], [6.0, Color(1.0, 0.85, 0.45, 0.95)], [2.5, Color(1.0, 1.0, 0.95)]]:
		var w: float = k[0] * f
		var pts := PackedVector2Array([o + Vector2(0, -w * 0.35)])
		var bot_ := PackedVector2Array()
		for i in 17:
			var x := lerpf(o.x + e.facing * 16.0, end, i / 16.0)
			var j := sin(i * 1.7 - t * 1.1) * 1.6
			var y := lerpf(o.y, beam_y - 42.0, i / 16.0)       # il plonge vers le sol
			pts.append(Vector2(x, y - w + j))
			bot_.append(Vector2(x, y + w + j))
		bot_.reverse()
		pts.append_array(bot_)
		pts.append(o + Vector2(0, w * 0.35))
		draw_colored_polygon(pts, k[1])
	draw_circle(o, 13.0 * f, Color(1.0, 0.9, 0.6, 0.7))
	draw_circle(o, 7.0 * f, Color(1.0, 1.0, 0.95))
