class_name Heroines
extends Node2D
## Mary Poppistons (meca) et Lagertha (barbare) : leurs projectiles et leurs deux ULTRA.
## Mary, LE GRAND FOURBI : les débris du décor volent vers elle, elle les boulonne en une énorme boule de ferraille,
## l'envoie d'un coup de pied : la boule avale les ennemis, bondit hors de l'écran, puis s'écrase contre la vitre, qui se brise.
## Lagertha, LE DRAKKAR : elle sonne du cor, la mer envahit la rue ; une vague énorme emporte les ennemis, son drakkar la suit,
## elle saute à la proue, et le dragon crache le feu sur le tas.

const JUNK := ["crate", "barrel", "tire_hd", "wreck_a", "reel_hd", "manhole_closed", "tire_hd", "crate", "can_hd", "barrel", "chain_hd", "tire_hd", "bar_hd", "crate", "tire_hd", "barrel", "manhole_closed", "can_hd"]
const BIG := ["wreck_a", "neon_car_a", "port_truck", "wreck_b", "neon_car_b"]      # les grosses pièces, au cœur de la boule
const N_JUNK := 36
const BUILD := 100               # la tornade de ferraille
const FLY := 104                 # fin du roulage (compté depuis BUILD) : la boule décolle
const DROP := 128                # elle réapparaît
const CRASH := 152               # elle percute l'écran
const GLASS_HOLD := 34           # l'écran fendu, avant qu'il se brise
const BALL_R := 80.0
const SEA_K := 0.62              # taille d'un pixel de la mer
const SEA := 40                  # la mer monte
const SAIL := 118                # le drakkar traverse, il s'arrête à SEA + SAIL
const ROAR := 30                 # le dragon se dresse
const FIRE := 74                 # il crache
const LEAP := 26                 # Lagertha revient à terre
const SHIP_W := 440.0
const WAVE_W := 560.0
const DECK := Vector2(0.775, 0.61)       # gaillard d'avant, en fractions de l'image du drakkar
const MAW := Vector2(0.95, 0.35)
static var _tex := {}

var kind := ""                   # "rivet", "hatchet", "ball", "drakkar"
var gx := 0.0
var gy := 0.0
var gz := 0.0
var dir := 1
var t := 0
var life := 60
var travel := 0.0
var h := 40.0
var rot := 0.0
var k := 0.0                     # avancement (boule : pièces arrivées, faille : ouverture)
var bits: Array = []
var stuck: Array = []            # ennemis collés à la boule
var big := 1.0
var zoom := 1.0
var glass_t := -1
var shards: Array = []
var wave_x := 0.0
var wave_k := 0.0                # hauteur de la vague (0..1)
var jets: Array = []             # gerbes d'écume en cours
var sea := 0.0                   # niveau de l'eau (0..1)
var sink := 0.0
var roar := -1.0                 # -1 il vogue, 0..1 le dragon se dresse


static func img(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = G.load_texture("res://assets/%s.png" % n)
	return _tex[n]


static func spawn(kd: String, x: float, y: float, d: int, ground := false) -> Heroines:
	var n := Heroines.new()
	n.kind = kd
	n.gx = x
	n.gy = y
	n.dir = d
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	n.position = Vector2(roundf(x), roundf(y))
	(G.game.ground_fx if ground else G.game.world).add_child(n)
	return n


## hachette ou rivet qui file droit devant le héros
static func shot(p: Player, m: Dictionary) -> void:
	var mary := p.hero_id == "meca"
	var n := spawn("rivet" if mary else "hatchet", p.gx + p.facing * (52.0 if mary else 30.0) * p.vis_scale, p.gy + 1, p.facing)
	n.h = p.body_h * (0.74 if mary else 0.7)
	n.travel = m.travel * p.vis_scale
	n.life = m.active + 2
	if mary:
		G.game._fx("flash", n.gx, p.gy, n.h, 7).size = 16.0


## la boule : chaque débris tourbillonne autour de Mary avant de se coller à sa place
static func ball(p: Node2D) -> Heroines:
	var n := spawn("ball", clampf(p.gx + p.facing * 84.0, G.game.cam_x + 95.0, G.game.cam_x + G.GAME_W - 95.0), p.gy + 2, p.facing)      # toujours à l'écran
	n.gz = BALL_R + 12.0
	n.life = 100000
	for i in BIG.size():
		var a := i * TAU / BIG.size() + 0.5
		n.bits.append({"tex": "props/" + BIG[i], "at": Vector2.from_angle(a) * BALL_R * 0.42, "rot": a * 1.3, "w": 124.0, "a0": randf() * TAU, "far": randf_range(330, 420), "t0": 18 + i * 13, "len": 34.0})
	for i in N_JUNK:
		var a := i * 2.39996
		var r := BALL_R * 0.76 * sqrt((i + 0.4) / N_JUNK)
		var nm: String = JUNK[i % JUNK.size()]
		n.bits.append({"tex": "props/" + nm, "at": Vector2.from_angle(a) * r, "rot": a * 1.7, "w": 50.0 if i % 3 != 0 else 62.0,
			"a0": randf() * TAU, "far": randf_range(240, 400), "t0": 2 + i * 1.9, "len": 30.0})
	return n


static func drakkar(p: Node2D) -> Heroines:
	var n := spawn("drakkar", G.game.cam_x + G.GAME_W * 0.5 - p.facing * 720.0, G.band(p.gx, p.gy).x + 22.0, p.facing)      # toujours au même niveau, où qu'elle soit
	n.wave_x = n.gx + p.facing * 150.0
	n.position = Vector2(0, roundf(n.gy))
	n.z_index = 40
	n.set_meta("home", Vector2(p.gx, p.gy))
	var front := Node2D.new()                             # la vague et l'eau passent devant la coque et devant les ennemis
	front.z_index = 4
	front.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	front.draw.connect(n._draw_sea.bind(front))
	n.add_child(front)
	n.set_meta("front", front)
	return n


func _physics_process(_d: float) -> void:
	t += 1
	match kind:
		"rivet", "hatchet":
			rot += 0.62 * dir
			if t > life:
				queue_free()
		"ball":
			_ball_tick()
		"drakkar":
			_drak_tick()
	queue_redraw()


func _draw() -> void:
	match kind:
		"rivet":
			var p := Vector2(dir * travel * t / float(life), -h)
			var d := Vector2(dir, 0)
			draw_line(p - d * 46.0, p, Color(1.0, 0.5, 0.12, 0.35), 5.0)
			draw_line(p - d * 24.0, p, Color(1.0, 0.78, 0.35, 0.8), 3.0)
			draw_circle(p, 3.2, Color(1.0, 0.95, 0.8))
		"hatchet":
			var tx := img("fx/hachette")
			var s: Vector2 = tx.get_size() * (40.0 / tx.get_height())
			var p := Vector2(dir * travel * t / float(life), -h)
			for g in 3:                                  # traînée de rotation
				draw_set_transform(p - Vector2(dir * (2 - g) * 9.0, 0), rot - dir * (2 - g) * 0.5, Vector2(dir, 1))
				draw_texture_rect(tx, Rect2(-s * 0.5, s), false, Color(1, 1, 1, [0.2, 0.42, 1.0][g]))
			draw_set_transform(Vector2.ZERO)
		"ball":
			_draw_ball()
		"drakkar":
			_draw_ship()


## Avance réelle : la boule grossit quand elle avale quelqu'un, et s'arrête avec l'ULTRA quoi qu'il arrive
func _ball_tick() -> void:
	if G.game == null or G.game.ultra_t <= 0:
		release()
		queue_free()
		return
	big = lerpf(big, 1.0 + stuck.size() * 0.055, 0.12)
	for w in stuck:
		if not is_instance_valid(w.e):
			continue
		var e: Node2D = w.e
		var c := Vector2(gx, gy - gz)
		var at: Vector2 = Vector2(w.at).rotated(rot) * big * zoom
		var r: float = w.r + rot
		if glass_t >= 0:                                 # écrasés contre la vitre, ils glissent
			c = _lens()
			at = Vector2(w.g) + Vector2(0, glass_t * 0.7 + pow(glass_t / 30.0, 3.0) * 6.0)
			r = w.r
		var sc := lerpf(1.0, 1.75, clampf((zoom - 1.0) / 2.0, 0.0, 1.0)) if glass_t < 0 else 1.75
		e.scale = Vector2(sc, sc * (1.0 if glass_t < 0 else 1.0 - 0.16 * exp(-glass_t * 0.2)))
		e.rotation = r if r != 0.0 else 0.001
		e.queue_redraw()
		e.z_index = 72 if zoom > 1.01 or glass_t >= 0 else 1
		e.position = c + at + Vector2(0, e.body_h * 0.5 * sc).rotated(r)


func swallow(e: Node2D) -> void:
	var a := (Vector2(e.gx, e.gy - e.body_h * 0.5) - Vector2(gx, gy - gz)).angle() - rot
	var i := stuck.size()
	stuck.append({"e": e, "at": Vector2.from_angle(a) * BALL_R * 0.8, "r": randf_range(0.25, 1.0) * (1 if i % 2 == 0 else -1),
		"g": Vector2.from_angle(i * 2.4 + 0.5) * Vector2(85 + (i % 3) * 70, 40 + (i % 2) * 42) + Vector2(0, -10)})


func release() -> void:
	for w in stuck:
		if is_instance_valid(w.e):
			w.e.rotation = 0.0
			w.e.scale = Vector2.ONE
			w.e.z_index = 0
			w.e.modulate.a = 1.0
			w.e.sync_node()
			w.e.queue_redraw()
	stuck.clear()


func _exit_tree() -> void:
	release()
	if kind == "drakkar" and G.game != null and is_instance_valid(G.game.ultra_by):
		G.game.ultra_by.rotation = 0.0
		G.game.ultra_by.z_index = 0


## Centre de l'écran, dans le monde
func _lens() -> Vector2:
	return Vector2(G.game.cam_x + G.GAME_W * 0.5, G.game.cam_y + 168.0)


## La vitre : des éclats en toile d'araignée, puis tout tombe
func crack_glass() -> void:
	glass_t = 0
	var ray := 20
	var rings := [0.0, 34.0, 84.0, 150.0, 240.0, 430.0]
	var pt := []
	for r in rings.size():
		var l := []
		for a in ray:
			l.append(Vector2.from_angle((a + randf_range(-0.28, 0.28)) * TAU / ray) * float(rings[r]) * randf_range(0.82, 1.18))
		pt.append(l)
	for r in rings.size() - 1:
		for a in ray:
			var q := PackedVector2Array([pt[r][a], pt[r][(a + 1) % ray], pt[r + 1][(a + 1) % ray], pt[r + 1][a]])
			var m := (q[0] + q[1] + q[2] + q[3]) * 0.25
			for v in 4:
				q[v] -= m
			shards.append({"q": q, "m": m, "s": randf_range(0.5, 0.95) if r == 0 else (randf_range(0.08, 0.5) if r == 1 else randf_range(0.03, 0.2)), "v": Vector2(m.x * 0.012 + randf_range(-1, 1), randf_range(-3.5, 0.5)), "w": randf_range(-0.09, 0.09)})


func _draw_ball() -> void:
	if glass_t >= 0:
		_draw_glass()
		return
	var c := Vector2(0, -gz)
	var k2 := clampf(k * 1.2, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
	if zoom <= 1.01:
		draw_circle(Vector2.ZERO, BALL_R * big * k2 * clampf(1.2 - gz / 700.0, 0.35, 1.0), Color(0, 0, 0, 0.42))
	draw_set_transform(Vector2.ZERO)
	if k < 1.0:                                          # tourbillon de poussière et arcs électriques entre la clé et la boule
		for i in 5:
			var ra := (70.0 + i * 46.0) * (0.75 + 0.25 * sin(t * 0.05 + i))
			var a0 := t * (0.16 - i * 0.012) + i * 1.4
			draw_set_transform(c + Vector2(-dir * 30.0, 30.0 - i * 20.0), 0.0, Vector2(1.0, 0.32))
			draw_arc(Vector2.ZERO, ra, a0, a0 + 2.4, 22, Color(0.85, 0.8, 0.95, 0.24 * k2), 3.0)
			draw_arc(Vector2.ZERO, ra + 7.0, a0 + 0.5, a0 + 1.9, 18, Color(1.0, 0.55, 0.8, 0.22 * k2), 2.0)
		draw_set_transform(Vector2.ZERO)
		if t % 5 < 3:
			var z := PackedVector2Array()
			var f0 := Vector2(-dir * 62.0, -78.0)
			for i in 9:
				z.append(f0.lerp(c, i / 8.0) + (Vector2(randf_range(-9, 9), randf_range(-9, 9)) if i % 8 != 0 else Vector2.ZERO))
			draw_polyline(z, Color(0.4, 0.95, 1.0, 0.5), 5.0)
			draw_polyline(z, Color(0.95, 1.0, 1.0), 1.8)
	var s0 := big * zoom
	if k > 0.35:                                         # cœur sombre : la masse paraît pleine
		draw_circle(c, BALL_R * 0.8 * s0 * clampf((k - 0.35) * 2.0, 0.0, 1.0), Color(0.09, 0.07, 0.1))
	for b in bits:
		var q := clampf((t - b.t0) / float(b.len), 0.0, 1.0)
		if t < b.t0:
			continue
		var tx := img(b.tex)
		var s: Vector2 = tx.get_size() * (float(b.w) / maxf(tx.get_width(), tx.get_height()))
		var home: Vector2 = c + Vector2(b.at).rotated(rot) * s0
		var u := 1.0 - q
		var swirl := Vector2.from_angle(b.a0 + q * q * 7.5) * float(b.far) * u
		swirl.y *= 0.42
		draw_set_transform(home + swirl, b.rot + rot + u * 9.0, Vector2.ONE * s0)
		draw_texture_rect(tx, Rect2(-s * 0.5, s), false, Color(0.9, 0.88, 0.92) if q >= 1.0 else Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	if zoom > 1.01:                                      # lignes de vitesse quand elle fonce vers nous
		var o := _lens() - position
		for i in 26:
			var d := Vector2.from_angle(i * TAU / 26.0 + sin(i * 9.1) * 0.1)
			draw_line(o + d * (170.0 + fposmod(i * 53.0 + t * 38.0, 120.0)), o + d * 460.0, Color(1, 1, 1, 0.4), 2.0)


func _draw_glass() -> void:
	var o := _lens() - position
	var fall := glass_t - GLASS_HOLD
	for sh in shards:
		var m: Vector2 = o + sh.m
		var r := 0.0
		if fall > 0:
			m += Vector2(sh.v) * fall + Vector2(0, 0.24 * fall * fall)
			r = float(sh.w) * fall
		else:
			m += Vector2(sh.m) * 0.012 * sin(glass_t * 2.6) * maxf(0.0, 1.0 - glass_t / 8.0)
		var q := PackedVector2Array()
		for v in sh.q:
			q.append(m + Vector2(v).rotated(r))
		var a := clampf(glass_t / 2.0, 0.0, 1.0)
		_quad(q, Color(0.8, 0.95, 1.0, (float(sh.s) + (0.12 if fall > 0 else 0.0)) * a))
		q.append(q[0])
		draw_polyline(q, Color(0.02, 0.03, 0.08, 0.55 * a), 2.6)
		draw_polyline(q, Color(0.92, 1.0, 1.0, 0.85 * a), 1.0)


## Point du drakkar (fractions de son image) dans le monde
func ship_at(f: Vector2) -> Vector2:
	var hh := SHIP_W * 436.0 / 748.0
	return Vector2(gx + dir * (f.x - 0.5) * SHIP_W, gy + 24.0 + sink - _bob() - (1.0 - f.y) * hh)


func _bob() -> float:
	return 14.0 * wave_k + 4.0 * sin(t * 0.09)


func _drak_tick() -> void:
	for s in jets:
		s.a += 1
	jets = jets.filter(func(s): return s.a < 48)
	if G.game == null or G.game.ultra_t <= 0:
		release()
		queue_free()
		return
	if G.game.ultra_t <= G.game.ULTRA_OUT:               # l'onde finale : l'eau se retire, le drakkar sombre
		release()
		sea = maxf(0.0, sea - 0.035)
		wave_k = maxf(0.0, wave_k - 0.05)
		sink += 7.0
		modulate.a = clampf(G.game.ultra_t / float(G.game.ULTRA_OUT) * 1.4, 0.0, 1.0)
		get_meta("front").queue_redraw()
		return
	var edge: float = G.game.cam_x + (G.GAME_W - 54.0 if dir > 0 else 54.0)
	for i in stuck.size():
		var w: Dictionary = stuck[i]
		if not is_instance_valid(w.e):
			continue
		var e: Node2D = w.e
		# portés par la crête, ils roulent dans l'écume ; au bord, ils s'entassent
		var goal: float = wave_x + dir * (150.0 - (i % 5) * 26.0)
		var pile: float = edge - dir * ((i % 4) * 42.0)
		goal = minf(goal, pile) if dir > 0 else maxf(goal, pile)
		w.x = lerpf(w.x, goal, 0.3)
		e.gx = clampf(w.x, G.arena_l + 20.0, G.arena_r - 20.0)      # ils retombent là où la vague les a jetés
		w.z = lerpf(w.z, 18.0 + 62.0 * wave_k * (0.5 + 0.5 * sin(t * 0.11 + i * 1.7)) + (i / 4) * 22.0, 0.14)
		if wave_k > 0.35:
			w.r += dir * 0.12
		e.rotation = w.r if absf(w.r) > 0.001 else 0.001
		e.position = Vector2(w.x, gy - w.z) + Vector2(0, e.body_h * 0.5).rotated(w.r)
		e.z_index = 42
		e.queue_redraw()
	get_meta("front").queue_redraw()


## une gerbe d'écume : x (monde), y (sous la surface), largeur
func jet(x: float, y: float, wide: float, late := 0) -> void:
	jets.append({"x": x, "y": y, "s": wide, "a": -late})


func wash(e: Node2D) -> void:
	stuck.append({"e": e, "x": e.gx, "z": e.gz + e.body_h * 0.5, "r": 0.0})


func _cell(tx: Texture2D, m: Dictionary, i: int) -> Rect2:
	return Rect2((i % int(m.cols)) * m.w, (i / int(m.cols)) * m.h, m.w, m.h)


static var _meta := {}
static func meta(n: String) -> Dictionary:
	if not _meta.has(n):
		_meta[n] = G.load_json("res://assets/fx/%s.json" % n)
	return _meta[n]


func _draw_ship() -> void:
	var m := meta("drakkar")
	var hh: float = SHIP_W * m.h / m.w
	var i: int = (t / 4) % int(m.sail) if roar < 0.0 else int(m.sail) + clampi(int(roar * m.roar), 0, int(m.roar) - 1)
	var tilt := (-0.05 * wave_k + 0.018 * sin(t * 0.09 + 0.8)) * dir
	var o := Vector2(gx, 24.0 + sink - _bob())
	draw_set_transform(o, tilt, Vector2(dir, 1))
	draw_texture_rect_region(img("fx/drakkar"), Rect2(-SHIP_W * 0.5, -hh, SHIP_W, hh), _cell(null, m, i))
	draw_set_transform(Vector2.ZERO)


func _draw_sea(n: Node2D) -> void:
	if G.game == null:
		return
	var x0: float = G.game.cam_x - 20.0
	var x1: float = x0 + G.GAME_W + 40.0
	var m := meta("vague")
	if wave_k > 0.02:
		var hh: float = WAVE_W * m.h / m.w * wave_k
		for g in [1, 0]:                                 # une seconde lame, plus sombre, derrière la première
			var i: int = (t / 5 + g * 3) % int(m.frames)
			n.draw_set_transform(Vector2(wave_x - dir * g * 210.0, 34.0 + sin(t * 0.08 + g) * 3.0), 0.0, Vector2(dir, 1))
			n.draw_texture_rect_region(img("fx/vague"), Rect2(-WAVE_W * 0.5, -hh * (0.62 if g else 1.0), WAVE_W, hh * (0.62 if g else 1.0)), _cell(null, m, i), Color(0.55, 0.7, 0.85, 0.75) if g else Color.WHITE)
		n.draw_set_transform(Vector2.ZERO)
	if sea <= 0.0:
		return
	# la mer qui couvre la rue (vidéo Higgsfield) : elle court dans le sens de la vague
	var q := meta("mer")
	var w: float = q.w * SEA_K
	var h: float = q.h * SEA_K
	var top := lerpf(120.0, -8.0, 1.0 - pow(1.0 - sea, 2.0)) + sin(t * 0.06) * 2.5
	var i: int = (t / 5) % int(q.frames)
	for k in 4:
		n.draw_set_transform(Vector2(x0 + (0.0 if dir > 0 else x1 - x0), top), 0.0, Vector2(dir, 1))
		n.draw_texture_rect_region(img("fx/mer"), Rect2(fposmod(t * 1.3, w) + (k - 1) * w, 0, w, h), _cell(null, q, i))
	n.draw_set_transform(Vector2.ZERO)
	n.draw_rect(Rect2(x0, top + h - 1.0, x1 - x0, 200.0), Color(0.05, 0.18, 0.28))
	# gerbes d'écume, là où l'eau frappe
	var gm := meta("gerbe")
	for s in jets:
		var f: int = int(s.a) / 3
		if s.a >= 0 and f < int(gm.frames):
			var gh: float = s.s * gm.h / gm.w
			n.draw_texture_rect_region(img("fx/gerbe"), Rect2(s.x - s.s * 0.5, s.y + 12.0 - gh, s.s, gh), _cell(null, gm, f), Color(1, 1, 1, minf(1.0, sea * 1.5)))
	# pluie et embruns
	for r in 34:
		var rx := x0 + fposmod(r * 97.3 - t * dir * 9.0, G.GAME_W + 40.0)
		var ry := -300.0 + fposmod(r * 61.7 + t * 17.0, 360.0)
		n.draw_line(Vector2(rx, ry), Vector2(rx - dir * 7.0, ry + 17.0), Color(0.75, 0.92, 1.0, 0.32 * sea), 1.0)


func _quad(q: PackedVector2Array, c) -> void:
	draw_primitive(q, c if c is PackedColorArray else PackedColorArray([c, c, c, c]), PackedVector2Array())


static var _node: Heroines = null


static func body(id: String) -> int:
	return BUILD + CRASH + GLASS_HOLD + 34 if id == "meca" else SEA + SAIL + ROAR + FIRE + LEAP


static func ultra(g: Node2D, p: Node2D, b: int) -> void:
	if p.hero_id == "meca":
		_fourbi(g, p, b)
	else:
		_drakkar(g, p, b)


static func _fourbi(g: Node2D, p: Node2D, b: int) -> void:
	var ts: Array = g._ultra_live()
	if b <= 1:
		if is_instance_valid(_node):
			_node.queue_free()
		if ts.size() > 0:                                # elle se tourne vers le gros de la bande
			var s := 0.0
			for e in ts:
				s += signf(e.gx - p.gx)
			p.facing = 1 if s >= 0.0 else -1
		p.gx = clampf(p.gx, g.cam_x + 40.0, g.cam_x + G.GAME_W - 40.0)
		_node = ball(p)
		Audio.cue("wind", 0.0, 0.0)
	var n := _node
	if not is_instance_valid(n):
		g._ua(p, "taunt", 0.5)
		return
	# 1. la tornade de ferraille : tout ce qui traîne vole vers elle, elle boulonne
	if b < BUILD:
		n.k = clampf(b / float(BUILD), 0.0, 1.0)
		g._ua(p, "build", b * 0.55 / 91.0)
		G.shake = maxf(G.shake, 1.0 + 3.5 * n.k)
		if b > 14 and b % 9 == 0:
			var f: Fx = g._fx("flash", n.gx - p.facing * 34.0, p.gy + 3, n.gz + randf_range(-36, 26), 7)
			f.size = 20.0
			for i in 7:
				var e: Fx = g._fx("ember", n.gx - p.facing * 38.0, p.gy + 3, n.gz + randf_range(-24, 14), 24)
				e.vel = Vector2(randf_range(-3.5, 3.5), randf_range(0.5, 4.5))
			Audio.cue("clash", -4.0, 0.14)
		if b % 6 == 0:
			g.fx_dust(n.gx + randf_range(-110, 110), p.gy + randf_range(-10, 14))
		return
	var c := b - BUILD
	n.k = 1.0
	# 2. le coup de botte
	if c < 24:
		g._ua(p, "atk3", c / 24.0)
	elif c < FLY:
		g._ua(p, "taunt", 0.35 + 0.3 * (c - 24) / 90.0)
	else:
		g._ua(p, "call", clampf((c - FLY) / 18.0, 0.0, 0.8))      # elle montre le ciel du bout de sa clé
	if c < 8:
		return
	if c == 8:
		G.shake = 12.0
		G.super_flash = 5
		Audio.cue("metal_hit", 3.0, 0.0)
		n.set_meta("x0", n.gx)
		g.fx_sheet("hit_heavy", n.gx - p.facing * 60.0, p.gy + 4, 150.0, p.facing < 0)
	var wall: float = g.cam_x + (G.GAME_W - 60.0 if p.facing > 0 else 60.0)
	var far: float = g.cam_x + (60.0 if p.facing > 0 else G.GAME_W - 60.0)
	if c < FLY:
		# 3. elle roule d'un mur à l'autre et avale tout le monde
		var r := (c - 8) / float(FLY - 8)
		var x0: float = n.get_meta("x0")
		var prev := n.gx
		n.gx = lerpf(x0, wall, clampf(r / 0.34, 0.0, 1.0)) if r < 0.34 else (lerpf(wall, far, (r - 0.34) / 0.42) if r < 0.76 else lerpf(far, g.cam_x + G.GAME_W * 0.5, (r - 0.76) / 0.24))
		n.rot += (n.gx - prev) / (BALL_R * n.big)
		n.gz = BALL_R * n.big - 6.0 + absf(sin(r * PI * 7.0)) * 16.0
		n.gz += 96.0 * maxf(0.0, 1.0 - absf(n.gx - p.gx) / 110.0) if r > 0.34 else 0.0       # elle saute par-dessus Mary
		if c % 3 == 0:
			var sm: Fx = g._fx("smoke", n.gx, p.gy - 1, 4, 34)
			sm.size = 20.0
			for i in 3:
				var em: Fx = g._fx("ember", n.gx, p.gy + 2, 4, 22)
				em.vel = Vector2(-signf(n.gx - prev) * randf_range(1.0, 4.0), randf_range(1.0, 4.0))
			G.shake = maxf(G.shake, 5.0)
		for e in ts:
			if e.has_meta("fourbi") and e.get_meta("fourbi") == n.get_instance_id():
				continue
			if absf(e.gx - n.gx) < 58.0 * n.big or r >= 0.99:
				e.set_meta("fourbi", n.get_instance_id())
				g._ultra_mark(e)
				g.fx_sheet("hit_heavy", e.gx, e.gy + 3, 110.0, p.facing < 0)
				if not e.is_boss:
					n.swallow(e)
		for q in [0.34, 0.76]:                           # elle percute les bords de l'écran
			if absf(r - q) < 0.5 / float(FLY - 8):
				G.shake = 15.0
				G.super_flash = 4
				Audio.cue("metal_hit", 4.0, 0.0)
				g.fx_sheet("hit_heavy", n.gx, p.gy + 4, 200.0, false)
	elif c < DROP:
		# 4. elle bondit hors de l'écran ; son ombre reste au milieu
		var u := (c - FLY) / float(DROP - FLY)
		n.gx = g.cam_x + G.GAME_W * 0.5
		n.rot += 0.2
		n.gz = BALL_R + 640.0 * ease(minf(1.0, u * 1.8), 0.6)
		if c == FLY:
			G.shake = 12.0
			g.fx_wave(n.gx, p.gy)
			Audio.cue("whoosh", 2.0, 0.0)
	elif c < CRASH:
		# 5. et fonce droit sur nous
		var u := (c - DROP) / float(CRASH - DROP)
		var o := n._lens()
		n.z_index = 70
		n.rot += 0.16
		n.zoom = lerpf(0.5, 4.4, u * u * u)
		n.gz = n.gy - lerpf(o.y - 210.0, o.y, ease(u, 0.6))
		G.shake = maxf(G.shake, 4.0 + 8.0 * u)
	elif n.glass_t < 0:
		# 6. la vitre de l'écran se fend
		n.crack_glass()
		G.shake = 22.0
		G.super_flash = 14
		Audio.cue("glass", 5.0, 0.0)
		Audio.cue("metal_hit", 4.0, 0.0)
	else:
		n.glass_t += 1
		if n.glass_t == GLASS_HOLD:                      # elle se brise, et tout retombe
			G.shake = 16.0
			G.super_flash = 8
			Audio.cue("glass", 5.0, 0.1)
			n.release()
			for i in 5:
				var x: float = g.cam_x + 80.0 + i * 120.0
				var ex = g.fx_sheet("explosion", x, p.gy + randf_range(-10, 16), randf_range(170, 215), i % 2 == 0)
				if ex != null:
					ex.delay = i * 4
	n.position = Vector2(roundf(n.gx), roundf(n.gy))


## Lagertha debout à la proue
static func _aboard(p: Node2D, n: Heroines, ox := 0.0) -> void:
	var d := n.ship_at(DECK)
	p.gx = d.x + ox
	p.gz = p.gy - d.y
	p.rotation = 0.001                                    # pas d'ombre au sol : elle est à bord


static func _drakkar(g: Node2D, p: Node2D, b: int) -> void:
	var ts: Array = g._ultra_live()
	if b <= 1:
		if is_instance_valid(_node):
			_node.queue_free()
		if ts.size() > 0:
			var s := 0.0
			for e in ts:
				s += signf(e.gx - p.gx)
			p.facing = 1 if s >= 0.0 else -1
		_node = drakkar(p)
		Audio.cue("wave", 2.0, 0.0)
	var n := _node
	if not is_instance_valid(n):
		g._ua(p, "taunt", 0.5)
		return
	var d := n.dir
	var home: Vector2 = n.get_meta("home")
	# 1. la mer monte dans la rue
	n.sea = clampf(b / float(SEA), 0.0, 1.0)
	var c := b - SEA
	var last := SEA + SAIL + ROAR + FIRE
	if c < 0:
		g._ua(p, "taunt", 0.25 + 0.5 * b / SEA)
		G.shake = maxf(G.shake, 1.0 + 4.0 * n.sea)
		return
	# 2. la vague, puis le drakkar sur son dos
	var x0: float = g.cam_x + G.GAME_W * 0.5 - d * 720.0
	var x1: float = g.cam_x + G.GAME_W * 0.5 - d * 150.0
	var u := clampf(c / float(SAIL), 0.0, 1.0)
	n.gx = lerpf(x0, x1, 1.0 - pow(1.0 - u, 1.7))
	n.wave_x = lerpf(x0 + d * 150.0, g.cam_x + G.GAME_W * 0.5 + d * 250.0, minf(1.0, u * 1.25))
	n.wave_k = clampf(c / 18.0, 0.0, 1.0) * lerpf(1.0, 0.3, clampf((c - SAIL * 0.86) / 26.0, 0.0, 1.0))
	if c < SAIL:
		G.shake = maxf(G.shake, 5.0)
		if c % 13 == 4:                                  # l'écume jaillit devant la vague et sous l'étrave
			n.jet(n.wave_x + d * randf_range(120, 210), randf_range(14, 40), randf_range(150, 230))
		if c % 17 == 9 and c > 20:
			n.jet(n.gx + d * 170.0, 44.0, randf_range(170, 210))
	for e in ts:
		if e.has_meta("drakkar") and e.get_meta("drakkar") == n.get_instance_id():
			continue
		if (n.wave_x + d * 170.0 - e.gx) * d > 0.0 or u >= 1.0:
			e.set_meta("drakkar", n.get_instance_id())
			g._ultra_mark(e)
			g.fx_sheet("hit_heavy", e.gx, e.gy + 3, 110.0, d < 0)
			n.jet(e.gx, e.gy - n.gy + 8.0, 170.0)
			if not e.is_boss:
				n.wash(e)
	# 3. elle bondit à la proue quand elle passe
	if not n.has_meta("jump") and ((n.ship_at(DECK).x - home.x) * d > -46.0 or c >= SAIL - 26):
		n.set_meta("jump", c)
		Audio.cue("sword", 0.0)
	if not n.has_meta("jump"):
		g._ua(p, "taunt", 0.75)
		return
	var j: int = c - int(n.get_meta("jump"))
	p.z_index = 41
	if b >= last:
		# 6. elle revient à terre d'un bond, hache levée
		var v := (b - last) / float(LEAP)
		var dk := n.ship_at(DECK)
		p.gx = lerpf(dk.x, home.x, v)
		p.gz = lerpf(p.gy - dk.y, 0.0, v) + 70.0 * sin(PI * v)
		g._ua(p, "superair_dive", v * 0.98)
		if b == last + LEAP - 1:
			p.gx = home.x
			p.gz = 0.0
			p.rotation = 0.0
			p.z_index = 0
			g._ultra_fire(false)
		return
	if j < 24:
		var v := j / 24.0
		_aboard(p, n)
		p.gx = lerpf(home.x, p.gx, v)
		p.gz = p.gz * v + 60.0 * sin(PI * v)
		g._ua(p, "jump", 0.2 + 0.6 * v)
	else:
		_aboard(p, n)
		g._ua(p, "idle", b / 4, true)
	var f := c - SAIL
	if f < 0:
		return
	# 4. le dragon de bois s'éveille
	n.roar = clampf(f / float(ROAR), 0.0, 1.0) * 0.62 if f < ROAR else 0.62 + 0.36 * fposmod((f - ROAR) / 16.0, 1.0)
	if f < ROAR:
		g._ua(p, "call", f / float(ROAR) * 0.8)
		if f == 6:
			Audio.cue("roar", 4.0, 0.0)
		G.shake = maxf(G.shake, 2.0 + 5.0 * n.roar)
		return
	# 5. il crache : un torrent de feu, de la gueule au bord de l'écran
	g._ua(p, "call", 0.8)
	var q := f - ROAR
	var m := n.ship_at(MAW)
	var ex: float = g.cam_x + (G.GAME_W + 10.0 if d > 0 else -10.0)
	if q == 0:
		G.super_flash = 10
		g._ultra_fire(true)
		Audio.cue("wave", 3.0, 0.2)
	G.shake = maxf(G.shake, 9.0)
	if q % 2 == 0:
		for i in 6:                                      # braises et langues de feu qui filent de la gueule
			var em: Fx = g._fx("ember", m.x, n.gy, n.gy - m.y + randf_range(-6, 6), randi_range(22, 34))
			em.vel = Vector2(d * randf_range(6.0, 13.0), randf_range(-4.5, 0.5))
			em.z_index = 46
	if q % 5 == 0 and q < FIRE - 12:
		var far := clampf(q / 18.0, 0.15, 1.0)
		for i in 3:
			var k := (i + randf()) / 3.0 * far
			var fr: Fx = g.fx_sheet("fire_burst", lerpf(m.x + d * 50.0, ex, k), n.gy + randf_range(4, 26), randf_range(110.0, 165.0), randf() < 0.5)
			if fr != null:
				fr.z_index = 44
	if q in [18, 34, 50]:
		var xp: Fx = g.fx_sheet("explosion", ex - d * randf_range(60, 190), n.gy + 18.0, 220.0, d < 0)
		if xp != null:
			xp.z_index = 44
		G.super_flash = 6
		Audio.cue("shotgun", 1.0, 0.1)
		for e in ts:
			g._ultra_mark(e)
