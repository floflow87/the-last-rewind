class_name Heroines
extends Node2D
## Mary Poppistons (meca) et Lagertha (barbare) : leurs projectiles et leurs deux ULTRA.
## Mary, LE GRAND FOURBI : les débris du décor volent vers elle, elle les boulonne en une énorme boule de ferraille,
## l'envoie d'un coup de pied : la boule avale les ennemis, bondit hors de l'écran, puis s'écrase contre la vitre, qui se brise.
## Lagertha, FENDRE LE MONDE : un seul coup de hache, le sol s'ouvre d'un bord à l'autre et crache la lave.

const JUNK := ["crate", "barrel", "tire_hd", "wreck_a", "reel_hd", "manhole_closed", "tire_hd", "crate", "can_hd", "barrel", "chain_hd", "tire_hd", "bar_hd", "crate", "tire_hd", "barrel", "manhole_closed", "can_hd"]
const BIG := ["wreck_a", "neon_car_a", "port_truck", "wreck_b", "neon_car_b"]      # les grosses pièces, au cœur de la boule
const N_JUNK := 36
const BUILD := 100               # la tornade de ferraille
const FLY := 104                 # fin du roulage (compté depuis BUILD) : la boule décolle
const DROP := 128                # elle réapparaît
const CRASH := 152               # elle percute l'écran
const GLASS_HOLD := 34           # l'écran fendu, avant qu'il se brise
const BALL_R := 80.0
const SPLIT_HIT := 40            # la hache touche le sol
const SPLIT_LEN := 150
static var _tex := {}

var kind := ""                   # "rivet", "hatchet", "ball", "rift"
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
var pts := PackedVector2Array()
var wid: Array = []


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


static func rift(p: Node2D, x0: float, x1: float) -> Heroines:
	var n := spawn("rift", 0.0, p.gy + 4, 1, true)
	n.gx = p.gx + p.facing * 62.0
	n.position = Vector2(0, roundf(n.gy))
	n.life = SPLIT_LEN + 30
	var x := x0 - 20.0
	while x < x1 + 20.0:
		n.pts.append(Vector2(x, randf_range(-9.0, 9.0)))
		n.wid.append(randf_range(8.0, 17.0))
		x += randf_range(16.0, 34.0)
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
		"rift":
			if t > life:
				queue_free()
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
		"rift":
			_draw_rift()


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
			w.e.sync_node()
			w.e.queue_redraw()
	stuck.clear()


func _exit_tree() -> void:
	release()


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


func _draw_rift() -> void:
	var a := clampf((life - t) / 26.0, 0.0, 1.0)
	var up := PackedVector2Array()
	var dn := PackedVector2Array()
	for i in pts.size():
		var d := absf(pts[i].x - gx)
		var o := clampf(k * 9.0 - d / 60.0, 0.0, 1.0)        # la faille court depuis la hache vers les deux bords
		if o <= 0.0:
			continue
		var w: float = wid[i] * o
		up.append(pts[i] - Vector2(0, w * 0.55))
		dn.append(pts[i] + Vector2(0, w * 0.75))
	if up.size() < 2:
		return
	var glow := 0.8 + 0.2 * sin(t * 0.5)
	# lueur qui monte de la faille
	for i in up.size() - 1:
		var hh := (70.0 + 26.0 * sin(t * 0.21 + i * 1.7)) * a
		_quad(PackedVector2Array([up[i], up[i + 1], up[i + 1] - Vector2(0, hh), up[i] - Vector2(0, hh)]),
			PackedColorArray([Color(1.0, 0.5, 0.12, 0.42 * a), Color(1.0, 0.5, 0.12, 0.42 * a), Color(1, 0.3, 0.05, 0), Color(1, 0.3, 0.05, 0)]))
	_slabs(up, a, false)
	for i in up.size() - 1:
		var q := func(e: float) -> PackedVector2Array:
			var m0 := (up[i] + dn[i]) * 0.5
			var m1 := (up[i + 1] + dn[i + 1]) * 0.5
			return PackedVector2Array([m0 + (up[i] - m0) * e, m1 + (up[i + 1] - m1) * e, m1 + (dn[i + 1] - m1) * e, m0 + (dn[i] - m0) * e])
		_quad(q.call(1.9), Color(1.0, 0.35, 0.06, 0.22 * a * glow))
		_quad(q.call(1.25), Color(0.1, 0.05, 0.05, a))
		_quad(q.call(0.9), Color(0.86, 0.2, 0.03, a))
		_quad(q.call(0.55), Color(1.0, 0.62, 0.14, a * glow))
		_quad(q.call(0.2), Color(1.0, 0.95, 0.7, a * glow))
	_slabs(dn, a, true)


## Dalles soulevées de part et d'autre : elles se dressent d'un coup, penchées, éclairées par la lave
func _slabs(line: PackedVector2Array, a: float, front: bool) -> void:
	for i in line.size() - 1:
		var j := int(absf(line[i].x)) % 7
		if front and j % 2 == 0:
			continue
		var o := clampf(k * 9.0 - absf(line[i].x - gx) / 60.0 - 0.4, 0.0, 1.0)
		var hh := (16.0 + j * (3.0 if front else 6.5)) * ease(o, 0.25) * a
		var lean := (j - 3) * 3.0
		var p0 := line[i]
		var p1 := line[i + 1]
		var t0 := p0 + Vector2(lean, -hh)
		var t1 := p1 + Vector2(lean - 4.0, -hh * (0.62 + 0.07 * j))
		var side := Color(0.2, 0.16, 0.2).lerp(Color(0.32, 0.25, 0.28), j / 6.0)
		_quad(PackedVector2Array([p0, p1, t1, t0]), PackedColorArray([Color(0.95, 0.4, 0.1), Color(0.8, 0.3, 0.08), side, side]) if not front else PackedColorArray([side.darkened(0.45), side.darkened(0.5), side, side]))
		_quad(PackedVector2Array([t0, t1, t1 + Vector2(5, -6), t0 + Vector2(7, -7)]), side.lightened(0.28))
		draw_polyline(PackedVector2Array([p0, t0, t0 + Vector2(7, -7), t1 + Vector2(5, -6), t1, p1]), Color(0.05, 0.03, 0.05, 0.9), 1.3)


func _quad(q: PackedVector2Array, c) -> void:
	draw_primitive(q, c if c is PackedColorArray else PackedColorArray([c, c, c, c]), PackedVector2Array())


# ------------------------------------------------------------------ les deux ULTRA, image par image (b = 0 au début)
static var _node: Heroines = null


static func body(id: String) -> int:
	return BUILD + CRASH + GLASS_HOLD + 34 if id == "meca" else SPLIT_LEN


static func ultra(g: Node2D, p: Node2D, b: int) -> void:
	if p.hero_id == "meca":
		_fourbi(g, p, b)
	else:
		_fendre(g, p, b)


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


static func _fendre(g: Node2D, p: Node2D, b: int) -> void:
	var ts: Array = g._ultra_live()
	if b < SPLIT_HIT:
		var bd: Vector2 = G.band(p.gx, p.gy)                     # elle se place au milieu de la rue : la faille doit se voir
		p.gy = move_toward(p.gy, clampf(p.gy, bd.x + 10.0, bd.x + (bd.y - bd.x) * 0.5), 4.0)
		g._ua(p, "split", b / float(SPLIT_HIT) * 0.40)          # la hache monte, l'air se charge
		if b % 3 == 0:
			var a := randf() * TAU
			var em: Fx = g._fx("ember", p.gx + cos(a) * 60.0, p.gy, 70.0 + sin(a) * 50.0, 14)
			em.vel = Vector2(-cos(a) * 3.6, -sin(a) * 3.0)
			em.gold = true
		if b == 20:
			p._gold_ring(p.gx, p.gy, 80.0, 0, 22)
		return
	g._ua(p, "split", 0.41 + 0.45 * clampf((b - SPLIT_HIT) / 100.0, 0.0, 1.0))
	if b == SPLIT_HIT:
		_node = rift(p, g.cam_x, g.cam_x + G.GAME_W)
		G.shake = 16.0
		G.super_flash = 10
		g.fx_sheet("hit_heavy", p.gx + p.facing * 62.0, p.gy + 4, 170.0, p.facing < 0)
		var cr: Fx = g._fx("crack", p.gx + p.facing * 62.0, p.gy + 3, 0, 90)
		cr.size = 80.0
		Audio.cue("wood_hit", 4.0, 0.0)
		Audio.cue("shotgun", -2.0, 0.0)
	if is_instance_valid(_node):
		_node.k = clampf((b - SPLIT_HIT) / 34.0, 0.0, 1.4)
	var c := b - SPLIT_HIT
	var ox: float = p.gx + p.facing * 62.0
	if c > 2 and c < 44 and c % 3 == 0:                        # le front de la faille soulève pierres et flammes
		for side in [-1, 1]:
			var x: float = ox + side * c * 15.0
			if x < g.cam_x - 10.0 or x > g.cam_x + G.GAME_W + 10.0:
				continue
			if c % 9 == 0:
				g.fx_sheet("fire_burst", x, p.gy + 2, randf_range(52.0, 72.0), side < 0)
			g.fx_dust(x, p.gy + 6)
			for i in 4:
				var em: Fx = g._fx("ember", x, p.gy, 4, randi_range(24, 40))
				em.vel = Vector2(randf_range(-1.5, 1.5), randf_range(3.0, 7.0))
			G.shake = maxf(G.shake, 7.0)
	for i in ts.size():
		var e: Node2D = ts[i]
		if c == 4 + int(absf(e.gx - ox) / 15.0):
			g._ultra_mark(e)
			g.fx_sheet("fire_burst", e.gx, e.gy + 3, 110.0, i % 2 == 0)
	if c == 52:
		g._ultra_fire(true)
	if c > 40 and c % 7 == 0:                                  # projections de lave
		var x: float = g.cam_x + randf() * G.GAME_W
		for i in 6:
			var em: Fx = g._fx("ember", x, p.gy + 4, 6, randi_range(26, 46))
			em.vel = Vector2(randf_range(-1.6, 1.6), randf_range(3.5, 7.5))
