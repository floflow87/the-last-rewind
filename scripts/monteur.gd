class_name Monteur
extends Regent
## LE MONTEUR, mini-boss du Cœur : il coupe ce qui dépasse du film. Une jauge, en deux temps.
## 1. COUPEZ ! : des traits de coupe tombent à travers toute la salle ; ruée ciseaux ouverts ; toupie.
## 2. sous la moitié : FAUX RACCORD (les deux moitiés de l'écran s'échangent) et ON LA REFAIT (il recolle un figurant).

const RED := Color(1.0, 0.32, 0.22)
const CUT_WAIT := 50
const SWAP_WAIT := 64
var cuts: Array = []             # traits de coupe : {x, t, wait}
var swap_t := -1                 # faux raccord : images avant l'échange
var swap_fx := 0


static func attach_editor(who: Enemy) -> Monteur:
	var r := Monteur.new()
	r.hello = "CETTE SCÈNE EST DE TROP."
	r.bye = "ON GARDE… LA PRISE…"
	r.tired = "PLUS DE PELLICULE !"
	Regent.setup(r, who)
	return r


func pool() -> Array:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--coups="):
			return a.trim_prefix("--coups=").split(",")
	return ["m_coupe", "m_ruee", "m_spin"] if act == 1 else ["m_raccord", "m_ruee", "m_coupe", "m_colle", "m_spin"]


func line(n: String) -> String:
	return {"m_coupe": "COUPEZ !", "m_ruee": "ÇA DÉPASSE !", "m_spin": "ON ACCÉLÈRE !", "m_raccord": "FAUX RACCORD !", "m_colle": "ON LA REFAIT !"}.get(n, "")


func _half() -> bool:
	if act > 1 or e.hp > e.hp_max / 2:
		return false
	act = 2
	bag.clear()
	e.spd *= 1.15
	e.spec_cd = 20
	gold_t = 10
	G.shake = maxf(G.shake, 6.0)
	Audio.cue("metal", 2.0)
	_say("TOUT EST À REMONTER !", RED, true)
	return true


func pick(_p: Fighter) -> String:
	return "e_cutdown" if randf() < 0.45 else "e_snip"


func _frame(n: String, i: int) -> Array:
	return [n, clampi(i, 0, int(Enemy._anims[e.kind][n].frames) - 1)]


func _echo_tick() -> void:
	pass


func _echo() -> Variant:
	return null


func _face(p: Fighter) -> void:
	if p != null:
		e.facing = 1 if p.gx >= e.gx else -1


func spec_tick(p: Fighter) -> void:
	match e.spec:
		"m_coupe": _cut_spec(p)
		"m_ruee": _run_spec(p)
		"m_spin": _whirl_spec(p)
		"m_raccord": _swap_spec(p)
		"m_colle": _splice_spec(p)


# ------------------------------------------------------------------ les traits de coupe
func _cut(x: float, wait := CUT_WAIT) -> void:
	cuts.append({"x": clampf(x, G.arena_l + 12.0, G.arena_r - 12.0), "t": -wait, "wait": wait})


func _waves_tick() -> void:
	super()
	for w in cuts:
		w.t += 1
		if w.t == 0:
			Audio.cue("sword", 1.0)
			G.shake = maxf(G.shake, 4.0)
			_smite(func(p): return absf(p.gx - w.x) < 17.0, "e_cutline", w.x)
	cuts = cuts.filter(func(w): return w.t < 16)
	swap_fx = maxi(0, swap_fx - 1)
	if swap_t >= 0:
		swap_t -= 1
		if swap_t == 0:
			_swap()


func _clear_waves() -> void:
	super()
	cuts.clear()
	swap_t = -1


## Trois volées : sur les héros, puis en grille, puis les deux ; la salle se découpe en bandes
func _cut_spec(p: Fighter) -> void:
	const GAP := 46
	var n := 3 if act == 1 else 5
	e.pose = _frame("plant", mini(9, e.spec_t / 4)) if e.spec_t < 20 + GAP * n else _frame("plant", 9 + (e.spec_t - 20 - GAP * n) / 6)
	if e.spec_t == 1:
		_face(p)
	if e.spec_t >= 20 and (e.spec_t - 20) % GAP == 0 and (e.spec_t - 20) / GAP < n:
		var i := (e.spec_t - 20) / GAP
		if i % 2 == 0:
			for h in _heroes():
				_cut(h.gx)
				_cut(h.gx + (86.0 if randf() < 0.5 else -86.0))
		else:
			var o := randf_range(0.0, 110.0)
			for k in 6:
				_cut(G.arena_l + o + k * 110.0)
		Audio.cue("select", -4.0, 0.0)
	if e.spec_t > 20 + GAP * n + 44:
		_done(220, 290, 60, 74)
		_say(tired)


## Ruée ciseaux ouverts, d'un bord à l'autre
func _run_spec(p: Fighter) -> void:
	const WIND := 32
	if e.spec_n % 2 == 0:
		if e.spec_t == 1:
			var b := _band()
			e.set_meta("lane", clampf(p.gy if p != null else e.gy, b.x + 6.0, b.y - 4.0))
			_face(p)
			e._hazard().lane(float(e.get_meta("lane")), e.facing, WIND, e)
		e.gy = lerpf(e.gy, float(e.get_meta("lane", e.gy)), 0.16)
		e.pose = _frame("attack", mini(7, e.spec_t / 4))
		if e.spec_t >= WIND:
			e.spec_n += 1
			e.spec_t = 0
			e.spec_hit.clear()
			Audio.cue("sword", 1.0)
		return
	e.pose = ["run", (e.spec_t / 2) % int(Enemy._anims[e.kind]["run"].frames)]
	e.gx += e.facing * 9.6
	e.invuln = maxi(e.invuln, 2)
	if e.spec_t % 3 == 0:
		G.game.fx_dust(e.gx - e.facing * 18.0, e.gy)
	if e.spec_t % 10 == 0:
		Audio.cue("select", -8.0, 0.1)
	_strike(e.gx, e.gy, 0.0, e.facing, "e_cutrun", null, e.spec_hit)
	var out: bool = e.gx < G.arena_l + 50.0 if e.facing < 0 else e.gx > G.arena_r - 50.0
	if not out and e.spec_t < 80:
		return
	e.invuln = 0
	if act > 1:
		_cut(e.gx - e.facing * 200.0, 36)       # il referme les ciseaux derrière lui
	if e.spec_n < (3 if act == 1 else 5):
		e.spec_n += 1
		e.spec_t = 0
	else:
		_done(220, 290, 60, 66)


func _whirl_spec(p: Fighter) -> void:
	const WIND := 26
	const LEN := 120
	if e.spec_t < WIND:
		e.pose = _frame("spin", e.spec_t * 2 / WIND)
		return
	var u := e.spec_t - WIND
	if u < LEN:
		e.pose = _frame("spin", 2 + (u / 3) % 13)
		e.invuln = maxi(e.invuln, 2)
		if u % 15 == 0:
			Audio.cue("slide", -3.0)
			e.spec_hit.clear()
		if p != null:
			e.gx += clampf(p.gx - e.gx, -2.9, 2.9)
			e.gy += clampf(p.gy - e.gy, -1.4, 1.4)
		_strike(e.gx, e.gy, 0.0, e.facing, "e_cutspin", null, e.spec_hit)
		return
	e.invuln = 0
	e.pose = _frame("spin", 15 + (u - LEN) / 6)
	if u > LEN + 20:
		_done(220, 290, 60, 84)
		_say("LA TÊTE LUI TOURNE !")


# ------------------------------------------------------------------ faux raccord
## Il coupe l'image au milieu et recolle les deux moitiés à l'envers : chacun se retrouve de l'autre côté
func _swap_spec(p: Fighter) -> void:
	const GAP := 118
	var u := (e.spec_t - 1) % GAP
	if e.spec_n >= 2:
		e.pose = _frame("plant", 9 + u / 6)
		if u > 30:
			_done(220, 290, 60, 80)
			_say(tired)
		return
	if u == 0:
		_face(p)
		swap_t = SWAP_WAIT
		Audio.cue("metal_hit", 0.0)
	e.pose = _frame("plant", mini(9, u / 5)) if u < SWAP_WAIT + 14 else _frame("slash", 4 + (u - SWAP_WAIT - 14) / 4)
	if u == SWAP_WAIT + 4:
		# et il coupe tout de suite là où l'on vient d'atterrir
		for h in _heroes():
			_cut(h.gx, 34)
	if u == GAP - 1:
		e.spec_n += 1


func _swap() -> void:
	swap_fx = 16
	gold_t = 12
	G.shake = maxf(G.shake, 7.0)
	Audio.cue("sword", 3.0)
	var half := (G.arena_r - G.arena_l) * 0.5
	var m := G.arena_l + half
	for f in G.game.players + get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(f) and f != e and f.hp > 0 and f.gx > G.arena_l and f.gx < G.arena_r:
			f.gx = clampf(f.gx + (half if f.gx < m else -half), G.arena_l + 14.0, G.arena_r - 14.0)
			f.sync_node()


# ------------------------------------------------------------------ on la refait
## Il recolle un figurant sur la pellicule ; tant qu'il colle, on peut l'interrompre… mais il encaisse
func _splice_spec(p: Fighter) -> void:
	if e.spec_t == 1:
		_face(p)
	e.pose = _frame("splice", e.spec_t / 5)
	if e.spec_t == 60:
		var alive := get_tree().get_nodes_in_group("enemies").filter(func(q): return q != e and q.hp > 0).size()
		if alive < 2:
			for i in 2 - alive:
				var x: float = clampf(e.gx + e.facing * (70.0 + i * 60.0), G.arena_l + 30.0, G.arena_r - 30.0)
				var q := Enemy.new()
				q.setup(["extra", "stunt", "usher"].pick_random())
				q.gx = x
				q.gy = _lane(i * 2)
				q.hp = roundi(q.hp_max * 0.6)
				q.invuln = 30
				G.game.world.add_child(q)
				q.sync_node()
				Seance.spawn("frame", e, q.gx, q.gy)
			gold_t = 6
			Audio.cue("reload", 0.0, 0.0)
		else:
			e.hp = mini(e.hp_max, e.hp + roundi(e.hp_max * 0.06))
			G.game.fx_text(e.gx, e.gy, 100, "RECOLLÉ !", GREEN)
	if e.spec_t > 92:
		_done(240, 320, 40, 40)


# ------------------------------------------------------------------ dessin
func _draw_ground() -> void:
	super()
	if not is_instance_valid(e):
		return
	var b := _band()
	for w in cuts:
		if w.t < 0:
			var q: float = 1.0 + w.t / float(w.wait)
			ground.draw_rect(Rect2(w.x - 17.0, b.x - 4.0, 34.0, b.y - b.x + 8.0), Color(RED, 0.08 + 0.2 * q))
			# pointillés de ciseaux, comme sur un patron
			var y := b.x - 4.0
			while y < b.y + 4.0:
				ground.draw_line(Vector2(w.x, y), Vector2(w.x, minf(y + 6.0, b.y + 4.0)), Color(1.0, 0.9, 0.75, 0.4 + 0.6 * q), 1.6)
				y += 11.0
	if swap_t > 0:
		var m := (G.arena_l + G.arena_r) * 0.5
		var k := 1.0 - float(swap_t) / SWAP_WAIT
		for s in [-1.0, 1.0]:
			for i in 3:
				var x: float = m + s * (70.0 + i * 80.0 - fmod(t * 2.0, 80.0))
				ground.draw_polyline(PackedVector2Array([Vector2(x + s * -10.0, b.x + 20.0), Vector2(x, (b.x + b.y) * 0.5), Vector2(x + s * -10.0, b.y - 20.0)]), Color(GOLD, 0.25 + 0.6 * k), 3.0)


func _draw() -> void:
	super()
	if not is_instance_valid(e):
		return
	var top: float = G.game.cam_y - 10.0
	var bot_y: float = G.game.cam_y + G.GAME_H + 10.0
	var b := _band()
	for w in cuts:
		if w.t >= 0:
			var k: float = 1.0 - w.t / 16.0
			draw_colored_polygon(PackedVector2Array([Vector2(w.x - 9.0 * k, top), Vector2(w.x + 9.0 * k, top), Vector2(w.x + 2.0 * k, b.y + 6.0), Vector2(w.x - 2.0 * k, b.y + 6.0)]), Color(1.0, 0.98, 0.9, k))
			draw_line(Vector2(w.x + 9.0 * k, top), Vector2(w.x + 2.0 * k, b.y + 6.0), Color(RED, k), 1.5)
		elif w.t > -12:
			draw_line(Vector2(w.x, top), Vector2(w.x, b.y), Color(RED, 0.5), 1.0)
	if swap_t > 0:
		var m := (G.arena_l + G.arena_r) * 0.5
		var k := 1.0 - float(swap_t) / SWAP_WAIT
		var y := top
		while y < bot_y:
			draw_line(Vector2(m, y), Vector2(m, y + 9.0), Color(1.0, 0.9, 0.7, 0.3 + 0.7 * k), 2.0)
			y += 16.0
	if swap_fx > 0:
		# la collure passe : deux bandes de pellicule et un trait blanc
		var k := swap_fx / 16.0
		var m := (G.arena_l + G.arena_r) * 0.5
		draw_rect(Rect2(m - 60.0 * k, top, 120.0 * k, bot_y - top), Color(0.06, 0.05, 0.05, 0.9 * k))
		for i in 14:
			for s in [-1.0, 1.0]:
				draw_rect(Rect2(m + s * 46.0 * k - 5.0, top + i * 28.0, 10.0 * k, 14.0), Color(1.0, 0.96, 0.85, k))
