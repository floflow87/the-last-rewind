class_name Seance
extends Node2D
## ENGINS DU CŒUR : cône de lampe de l'Ouvreuse, cadran qui ralentit de l'Horloger, déclic de l'Opérateur,
## roues dentées de Marius, aiguilles. Tout est annoncé au sol avant de frapper.

const TEAL := Color(0.35, 0.95, 0.9)
const BRASS := Color(1.0, 0.76, 0.34)
const SLOW_R := Vector2(74.0, 26.0)
const SLOW_IN := 34
const SLOW_LIFE := 300
const BEAM_LEN := 150.0
const FILM_X := Vector2(70.0, 230.0)     # cadre du viseur, devant l'Opérateur
const FREEZE := 54
static var _tex := {}

var kind := ""                   # "slow", "cone", "film", "frame", "gear", "hand"
var who: Enemy = null
var t := 0
var gx := 0.0
var gy := 0.0
var dir := 1
var vy := 0.0
var wait := 0
var last := {}                   # héros -> position à l'image précédente
var hits := {}
var frozen: Array = []


static func img(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = G.load_texture("res://assets/props/coeur_%s.png" % n)
	return _tex[n]


static func spawn(k: String, e: Enemy, x: float, y: float) -> Seance:
	var h := Seance.new()
	h.kind = k
	h.who = e
	h.gx = x
	h.gy = y
	h.dir = e.facing
	h.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	h.position = Vector2(roundf(x), roundf(y))
	(G.game.ground_fx if k in ["slow", "cone"] else G.game.world).add_child(h)
	return h


func _hit(p: Fighter, m: String, d := 0) -> void:
	if not is_instance_valid(who):
		return
	var f := who.facing
	who.facing = d if d != 0 else (1 if p.gx >= gx else -1)
	p.take_hit(who, Moves.get_move(m))
	who.facing = f
	G.game.fx_spark(p.gx, p.gy + 1, p.gz + 36.0, true, p)


func _open(p) -> bool:
	return is_instance_valid(p) and p.lives > 0 and p.invuln <= 0 and not (p.state in [G.ST.DEAD, G.ST.KNOCKDOWN, G.ST.AIRBORNE, G.ST.GRABBED, G.ST.GETUP])


func _busy(m: String) -> bool:
	return is_instance_valid(who) and who.state == G.ST.ATTACK and who.move != null and who.move.name == m


func _physics_process(_d: float) -> void:
	if G.game == null or G.game.ultra_t > 0 or G.game.rewind_t > 0:
		return
	t += 1
	match kind:
		"slow":
			# dans le cercle, le temps coule deux fois moins vite pour les héros
			if t > SLOW_IN:
				for p in G.game.players:
					if not is_instance_valid(p) or p.lives <= 0:
						continue
					var q := Vector2(p.gx, p.gy)
					if last.has(p) and Vector2((p.gx - gx) / SLOW_R.x, (p.gy - gy) / SLOW_R.y).length() < 1.0:
						var m: Vector2 = q - last[p]
						if m.length() < 14.0:
							q = last[p] + m * 0.42
							p.gx = q.x
							p.gy = q.y
					last[p] = q
			if t > SLOW_LIFE or not is_instance_valid(who) or who.hp <= 0 and t < SLOW_LIFE - 30:
				if t < SLOW_LIFE - 30:
					t = SLOW_LIFE - 30          # l'Horloger battu, son cadran s'arrête
				elif t > SLOW_LIFE:
					queue_free()
		"cone":
			if not _busy("e_beam"):
				queue_free()
				return
			gx = who.gx
			gy = who.gy
			var u: int = who.mframe - who.move.startup
			if u == 1:
				Audio.cue("select", -4.0, 0.0)
			if u > 0 and u <= who.move.active:
				for p in G.game.players:
					var dx: float = (p.gx - gx) * who.facing
					if _open(p) and not hits.has(p) and dx > 16.0 and dx < BEAM_LEN and p.gz < 60.0 and absf(p.gy - gy) < 6.0 + dx * 0.10:
						hits[p] = true
						_hit(p, "e_dazzle", who.facing)
						G.game.fx_text(p.gx, p.gy, 86, "ÉBLOUI !", Color(1.0, 0.97, 0.8))
		"film":
			_film_tick()
		"frame":
			if t > 40:
				queue_free()
				return
		"gear":
			if wait > 0:
				wait -= 1
			else:
				gx += dir * 5.2
				gy += vy
				var b := G.band(clampf(gx, G.arena_l + 10.0, G.arena_r - 10.0), gy)
				if vy != 0.0 and (gy < b.x + 6.0 or gy > b.y - 4.0):
					vy = -vy             # elle rebondit sur les bords du sol
					gy = clampf(gy, b.x + 6.0, b.y - 4.0)
					Audio.cue("metal_hit", -10.0)
				if t % 9 == 0:
					G.game.fx_spark(gx, gy + 1, 3.0, false)
				for p in G.game.players:
					if _open(p) and absf(p.gx - gx) < 21.0 and absf(p.gy - gy) < 8.0 and p.gz < 32.0 and t - int(hits.get(p, -99)) > 50:
						hits[p] = t
						_hit(p, "e_gear", dir)
				if gx < G.arena_l - 60.0 or gx > G.arena_r + 60.0:
					queue_free()
					return
		"hand":
			# aiguille d'horloge : son ombre s'allonge, elle se plante, puis elle s'efface
			if t == wait:
				Audio.cue("metal_hit", -8.0)
				G.shake = maxf(G.shake, 2.5)
				G.game.fx_dust(gx, gy)
				for i in 5:
					var em: Fx = G.game._fx("ember", gx, gy, 3, 22)
					em.vel = Vector2(randf_range(-2.6, 2.6), randf_range(1.5, 4.5))
				var ck: Fx = G.game._fx("crack", gx, gy, 0, 34)
				ck.size = 24.0
				for p in G.game.players:
					if _open(p) and p.gz < 60.0 and Vector2((p.gx - gx) / 24.0, (p.gy - gy) / 11.0).length() < 1.0:
						_hit(p, "e_hand")
			if t > wait + 54:
				queue_free()
				return
	position = Vector2(roundf(gx), roundf(gy))
	queue_redraw()


## « On ne bouge plus ! » : le cadre suit, se fige, puis le déclic arrête tous ceux qui sont dedans
func _film_tick() -> void:
	if t > 1000:
		# les héros pris sur l'image restent figés, puis repartent
		frozen = frozen.filter(func(p): return is_instance_valid(p) and p.hp > 0)
		for p in frozen:
			p.hitstop = 2
		if t > 1000 + FREEZE:
			queue_free()
		return
	if not _busy("e_film"):
		queue_free()
		return
	gx = who.gx
	gy = who.gy
	var su: int = who.move.startup
	if who.mframe in [su - 40, su - 24, su - 12]:
		Audio.cue("select", -6.0, 0.0)
	if who.mframe < su:
		return
	Audio.cue("reload", 0.0, 0.0)
	G.super_flash = 10
	for p in G.game.players:
		if _open(p) and _in_frame(p):
			frozen.append(p)
			G.game.fx_text(p.gx, p.gy, 90, "ARRÊT SUR IMAGE !", Color(1.0, 0.97, 0.8))
	t = 1000


func _in_frame(p) -> bool:
	var dx: float = (p.gx - gx) * who.facing
	return dx > FILM_X.x and dx < FILM_X.y and absf(p.gy - gy) < 17.0 and p.gz < 70.0


func _ell(r: Vector2, c: Color, w := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		pts.append(Vector2(cos(TAU * i / 32.0) * r.x, sin(TAU * i / 32.0) * r.y))
	if w > 0.0:
		draw_polyline(pts, c, w)
	else:
		draw_colored_polygon(pts.slice(0, 32), c)


func _draw() -> void:
	match kind:
		"slow":
			var k := clampf(float(t) / SLOW_IN, 0.0, 1.0) * clampf((SLOW_LIFE - t) / 30.0, 0.0, 1.0)
			var tx := img("cadran")
			var a := t * (0.05 if t < SLOW_IN else 0.008)
			draw_set_transform_matrix(Transform2D(0.0, Vector2(SLOW_R.x, SLOW_R.y) * (1.6 - 0.6 * k), 0.0, Vector2.ZERO) * Transform2D(a, Vector2.ZERO))
			draw_texture_rect(tx, Rect2(-1, -1, 2, 2), false, Color(1, 1, 1, 0.62 * k))
			draw_set_transform(Vector2.ZERO)
			_ell(SLOW_R, Color(TEAL, 0.85 * k), 2.0)
			for i in 3:
				_ell(SLOW_R * fposmod(1.0 - t * 0.006 + i / 3.0, 1.0), Color(TEAL, 0.35 * k), 1.0)
		"cone":
			if not _busy("e_beam"):
				return
			var su: int = who.move.startup
			var on: bool = who.mframe > su
			var k := clampf(float(who.mframe) / su, 0.0, 1.0)
			var d := float(who.facing)
			var a := (0.6 if on else 0.10 + 0.14 * k)
			var c := Color(1.0, 0.97, 0.78)
			draw_polygon(PackedVector2Array([Vector2(d * 30.0, -4), Vector2(d * BEAM_LEN, -20), Vector2(d * (BEAM_LEN + 8), 0), Vector2(d * BEAM_LEN, 20), Vector2(d * 30.0, 4)]),
				PackedColorArray([Color(c, a), Color(c, a * 0.25), Color(c, a * 0.2), Color(c, a * 0.25), Color(c, a)]))
			draw_polyline(PackedVector2Array([Vector2(d * 30.0, -4), Vector2(d * BEAM_LEN, -20), Vector2(d * BEAM_LEN, 20), Vector2(d * 30.0, 4)]), Color(1.0, 0.5, 0.25, 0.8 * k), 1.0)
			if on:
				var z := -58.0 * who.vis_scale
				draw_polygon(PackedVector2Array([Vector2(d * 44.0, z - 4), Vector2(d * BEAM_LEN, z - 34), Vector2(d * BEAM_LEN, 18), Vector2(d * 44.0, z + 5)]), PackedColorArray([Color(c, 0.85), Color(c, 0.04), Color(c, 0.10), Color(c, 0.85)]))
		"film":
			if t > 1000:
				var k := 1.0 - float(t - 1000) / FREEZE
				for p in frozen:
					if is_instance_valid(p):
						_frame_box(Rect2(p.gx - gx - 34.0, p.gy - gy - p.gz - 88.0, 68.0, 96.0), Color(1, 1, 1, 0.4 + 0.6 * k), true)
				return
			if not _busy("e_film"):
				return
			var k := clampf(float(who.mframe) / who.move.startup, 0.0, 1.0)
			var d := float(who.facing)
			var x0 := FILM_X.x if d > 0 else -FILM_X.y
			var c := Color(1.0, 0.3, 0.22) if k > 0.65 else Color(1.0, 0.97, 0.8)
			draw_rect(Rect2(x0, -17, FILM_X.y - FILM_X.x, 34), Color(c, 0.08 + 0.16 * k))
			_frame_box(Rect2(x0, -92, FILM_X.y - FILM_X.x, 109), Color(c, 0.5 + 0.5 * k), who.mframe % 16 < 9)
		"frame":
			_frame_box(Rect2(-34, -96, 68, 104), Color(1, 1, 1, 1.0 - t / 40.0), t % 8 < 5)
		"gear":
			var tx := img("engrenage")
			_ell(Vector2(17, 5), Color(0, 0, 0, 0.4))
			if wait > 0:
				draw_rect(Rect2(0 if dir > 0 else -640, -8, 640, 16), Color(1.0, 0.4, 0.2, 0.10 + 0.10 * absf(sin(t * 0.3))))
			draw_set_transform(Vector2(0, -19), t * 0.24 * dir * (0.3 if wait > 0 else 1.0), Vector2.ONE)
			draw_texture_rect(tx, Rect2(-21, -21, 42, 42), false)
			draw_set_transform(Vector2.ZERO)
		"hand":
			var q := clampf(float(t) / wait, 0.0, 1.0)
			var fade := clampf(1.0 - (t - wait - 34) / 20.0, 0.0, 1.0)
			_ell(Vector2(24, 11), Color(1.0, 0.3, 0.15, (0.08 + 0.2 * q) * fade))
			_ell(Vector2(24, 11), Color(1.0, 0.5, 0.25, 0.9 * fade), 1.5)
			var z := maxf(0.0, (wait - t) / 17.0) * 380.0
			if z < 380.0:
				_hand(Vector2(0, -z), Color(1, 1, 1, fade))


## Une flèche forgée dans une aiguille d'horloge (image Higgsfield), pointe en bas
func _hand(o: Vector2, c: Color) -> void:
	var tx := img("fleche")
	var hh := 142.0
	var w := hh * tx.get_width() / tx.get_height() * 1.35
	c = Color(1.35, 1.3, 1.2, c.a)                       # l'acier brille : on doit la voir venir
	var shake := sin(t * 1.9) * 0.05 * clampf(1.0 - (t - wait) / 16.0, 0.0, 1.0) if t >= wait else 0.0
	if t < wait:                                         # sillage de lumière dans la chute
		draw_polygon(PackedVector2Array([o + Vector2(-9, -hh * 0.3), o + Vector2(9, -hh * 0.3), o + Vector2(2, -hh - 120.0), o + Vector2(-2, -hh - 120.0)]),
			PackedColorArray([Color(1.0, 0.8, 0.35, 0.5), Color(1.0, 0.8, 0.35, 0.5), Color(1.0, 0.9, 0.6, 0.0), Color(1.0, 0.9, 0.6, 0.0)]))
		for i in 2:
			draw_set_transform(o - Vector2(0, 34.0 * (i + 1)))
			draw_texture_rect(tx, Rect2(-w * 0.5, -hh, w, hh), false, Color(1.0, 0.85, 0.5, 0.28 - i * 0.12))
		draw_set_transform(o)
		draw_texture_rect(tx, Rect2(-w * 0.5, -hh, w, hh), false, c)
	else:                                                # plantée : la pointe disparaît dans le sol, la hampe vibre
		var cutp := 0.86
		draw_set_transform(o + Vector2(0, 2), shake, Vector2.ONE)
		draw_texture_rect_region(tx, Rect2(-w * 0.5, -hh * cutp, w, hh * cutp), Rect2(0, 0, tx.get_width(), tx.get_height() * cutp), c)
	draw_set_transform(Vector2.ZERO)


## Les quatre coins d'un viseur, et sa croix
func _frame_box(r: Rect2, c: Color, rec: bool) -> void:
	for q in [[r.position, 1, 1], [r.position + Vector2(r.size.x, 0), -1, 1], [r.end, -1, -1], [r.position + Vector2(0, r.size.y), 1, -1]]:
		draw_line(q[0], q[0] + Vector2(q[1] * 16.0, 0), c, 2.5)
		draw_line(q[0], q[0] + Vector2(0, q[2] * 16.0), c, 2.5)
	var m := r.get_center()
	draw_line(m - Vector2(6, 0), m + Vector2(6, 0), Color(c, 0.6 * c.a), 1.0)
	draw_line(m - Vector2(0, 6), m + Vector2(0, 6), Color(c, 0.6 * c.a), 1.0)
	if rec:
		draw_circle(r.position + Vector2(12, 12), 3.5, Color(1.0, 0.2, 0.15, c.a))
