class_name Heroines
extends Node2D
## Mary Poppistons (meca) et Lagertha (barbare) : leurs projectiles et leurs deux ULTRA.
## Mary, LE GRAND FOURBI : les débris du décor volent vers elle, elle les boulonne en une énorme boule de ferraille,
## l'envoie d'un coup de pied : la boule traverse l'arène, rebondit, revient et éclate.
## Lagertha, FENDRE LE MONDE : un seul coup de hache, le sol s'ouvre d'un bord à l'autre et crache la lave.

const JUNK := ["crate", "barrel", "tire_hd", "wreck_a", "reel_hd", "manhole_closed", "tire_hd", "crate", "can_hd", "barrel", "chain_hd", "tire_hd", "bar_hd", "crate", "tire_hd", "barrel", "manhole_closed", "can_hd"]
const BUILD := 104               # elle visse, tape, serre
const ROLL := 96                 # aller et retour de la boule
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


## la boule : chaque débris part d'un bout de l'écran et vient se coller à sa place
static func ball(p: Node2D) -> Heroines:
	var n := spawn("ball", p.gx + p.facing * 78.0, p.gy + 2, p.facing)
	n.gz = BALL_R + 12.0
	n.life = 100000
	const N := 34
	for i in N:
		var a := i * 2.39996
		var r := BALL_R * 0.72 * sqrt((i + 0.4) / N)
		n.bits.append({"tex": "props/" + JUNK[i % JUNK.size()], "at": Vector2.from_angle(a) * r, "rot": a * 1.7, "w": 86.0 if JUNK[i % JUNK.size()] == "wreck_a" else 50.0 if i % 3 != 0 else 60.0,
			"from": Vector2(randf_range(-330, 330), randf_range(40, 75)) if i % 2 == 0 else Vector2(randf_range(-380, 380), randf_range(-260, -200)), "t0": 4 + i * 2.2})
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


func _draw_ball() -> void:
	var c := Vector2(0, -gz)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, BALL_R * clampf(k * 1.2, 0.0, 1.0), Color(0, 0, 0, 0.38))
	if k > 0.35:                                         # cœur sombre : la masse paraît pleine
		draw_circle(c, BALL_R * 0.78 * clampf((k - 0.35) * 2.0, 0.0, 1.0), Color(0.09, 0.07, 0.1))
	for b in bits:
		var q := clampf((t - b.t0) / 20.0, 0.0, 1.0)
		if q <= 0.0:
			continue
		var tx := img(b.tex)
		var s: Vector2 = tx.get_size() * (float(b.w) / maxf(tx.get_width(), tx.get_height()))
		var home: Vector2 = c + b.at.rotated(rot)
		var at: Vector2 = Vector2(b.from).lerp(home, ease(q, 2.2)) - Vector2(0, sin(q * PI) * 40.0)
		draw_set_transform(at, b.rot + rot + (1.0 - q) * 7.0, Vector2.ONE)
		draw_texture_rect(tx, Rect2(-s * 0.5, s), false, Color(0.86, 0.84, 0.88) if q >= 1.0 else Color.WHITE)
	draw_set_transform(Vector2.ZERO)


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
	return BUILD + ROLL + 24 if id == "meca" else SPLIT_LEN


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
	var n := _node
	if not is_instance_valid(n):
		return
	n.k = clampf(b / float(BUILD), 0.0, 1.0)
	if b < BUILD - 12:
		g._ua(p, "build", b * 0.55 / 91.0)
		if b > 20 and b % 14 == 0:
			var f: Fx = g._fx("flash", n.gx - p.facing * 30.0, p.gy + 3, n.gz + randf_range(-30, 20), 7)
			f.size = 16.0
			for i in 5:
				var e: Fx = g._fx("ember", n.gx - p.facing * 34.0, p.gy + 3, n.gz + randf_range(-20, 10), 20)
				e.vel = Vector2(randf_range(-2.5, 2.5), randf_range(0.5, 3.5))
			Audio.cue("clash", -5.0, 0.12)
			G.shake = maxf(G.shake, 2.5)
		return
	var c := b - (BUILD - 12)
	if c < 26:
		g._ua(p, "atk3", c / 26.0)                      # et un bon coup de botte
	else:
		g._ua(p, "taunt", 0.35 + 0.3 * (c - 26) / 90.0)
	if c < 8:
		return
	var r := (c - 8) / float(ROLL)
	if c == 8:
		G.shake = 9.0
		Audio.cue("metal_hit", 2.0, 0.0)
		n.set_meta("x0", n.gx)
		for e in ts:
			e.set_meta("fourbi", 0)
	if r <= 1.0:
		var x0: float = n.get_meta("x0")
		var wall: float = g.cam_x + (G.GAME_W - 30.0 if p.facing > 0 else 30.0)
		var far: float = g.cam_x + (30.0 if p.facing > 0 else G.GAME_W - 30.0)
		var x := lerpf(x0, wall, clampf(r / 0.38, 0.0, 1.0)) if r < 0.38 else lerpf(wall, far, (r - 0.38) / 0.62)
		var prev := n.gx
		n.rot += (x - n.gx) / BALL_R
		n.gx = x
		n.gz = BALL_R - 6.0 + absf(sin(r * PI * 5.0)) * 14.0 * (1.0 - r)
		if (prev < p.gx) != (x < p.gx):                  # elle saute par-dessus Mary au retour
			G.shake = 4.0
		if r > 0.38:
			n.gz += 74.0 * maxf(0.0, 1.0 - absf(x - p.gx) / 90.0)
		n.position = Vector2(roundf(n.gx), roundf(n.gy))
		if c % 5 == 0:
			var sm: Fx = g._fx("smoke", x, p.gy - 1, 4, 34)
			sm.size = 16.0
			G.shake = maxf(G.shake, 4.0)
		for e in ts:
			var go := 1 if r < 0.38 else 2
			if absf(e.gx - x) < 40.0 and int(e.get_meta("fourbi", 0)) < go:
				e.set_meta("fourbi", go)
				g._ultra_mark(e)
				g.fx_sheet("hit_heavy", e.gx, e.gy + 3, 95.0, p.facing < 0)
		if absf(r - 0.38) < 0.006:
			G.shake = 12.0
			Audio.cue("metal_hit", 3.0, 0.0)
	elif n.k < 2.0:
		n.k = 2.0
		burst(g, n)


## la boule éclate : les pièces repartent dans tous les sens
static func burst(g: Node2D, n: Heroines) -> void:
	g.fx_sheet("explosion", n.gx, n.gy + 4, 215.0, false)
	for i in 26:
		var e: Fx = g._fx("ember", n.gx, n.gy, 40, randi_range(24, 44))
		e.vel = Vector2.from_angle(randf_range(0.1, PI - 0.1)) * randf_range(2.0, 6.0)
	G.shake = 13.0
	G.super_flash = 8
	n.queue_free()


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
