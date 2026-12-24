class_name BossHazard
extends Node2D
## ATTAQUES D'ARÈNE DES BOSS : tout est annoncé au sol avant de frapper.
## "spear" : javelot lancé par la foule ; "coin" : roulette-lame qui tombe puis roule ; "case" : case de roulette qui explose en or ;
## "lane" : couloir de charge (préavis seulement) ; "shield" : bouclier de Varron, qui ricoche et qu'on peut lui renvoyer.

const R := Vector2(30.0, 11.0)       # zone d'impact d'un javelot ou d'une pièce
const FALL := 16                     # images de chute
const SHIELD_LEN := 230              # il ricoche, puis revient
static var _shield_tex: Texture2D = null

var kind := "spear"
var gx := 0.0
var gy := 0.0
var gz := 0.0
var vx := 0.0
var vy := 0.0
var t := 0
var delay := 50
var owner_e = null
var hit_list := {}                   # joueur -> image du dernier coup reçu
var x1 := 0.0                        # "case" : bord droit
var band := Vector2.ZERO             # "case" : haut et bas du sol
var hot := false                     # "case" : c'est elle qui va exploser
var red := false
var coming_back := false             # "shield" : il rentre
var sent_by = null                   # "shield" : joueur qui l'a renvoyé
var keep := false                    # "shield" : Varron ne le rattrapera pas (il vient de le jeter)


func drop(k: String, x: float, y: float, wait: int, by) -> void:
	kind = k
	gx = x
	var b := G.band(x, y)
	gy = clampf(y, b.x + 6.0, b.y - 4.0)
	delay = wait
	owner_e = by
	position = Vector2(roundf(gx), roundf(gy))


func roulette(xa: float, xb: float, bd: Vector2, is_red: bool, is_hot: bool, wait: int, by) -> void:
	kind = "case"
	gx = xa
	x1 = xb
	band = bd
	red = is_red
	hot = is_hot
	delay = wait
	owner_e = by
	position = Vector2(roundf(xa), roundf(bd.x))         # dessinée sous les personnages


func lane(y: float, dir: int, wait: int, by) -> void:
	kind = "lane"
	gy = y
	vx = dir
	delay = wait
	owner_e = by
	position = Vector2(G.arena_l, roundf(y) - 14.0)


## Couloir électrisé par le troisième rail de Rail : il rougeoie, puis la foudre le balaie ; un saut l'évite aussi
func volt(ya: float, yb: float, wait: int, by) -> void:
	kind = "volt"
	band = Vector2(ya, yb)
	delay = wait
	owner_e = by
	position = Vector2(G.arena_l, roundf(ya))


func shield(x: float, y: float, dir: int, aim_y: float, by, lost := false) -> void:
	kind = "shield"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	gx = x
	gy = y
	gz = 34.0
	owner_e = by
	keep = lost
	vx = dir * 5.0
	vy = clampf((aim_y - y) / 45.0, -1.5, 1.5)
	if absf(vy) < 0.7:
		vy = 0.7 if randf() < 0.5 else -0.7
	position = Vector2(roundf(gx), roundf(gy))


func _strike(p, dir: int, mv: String, big := true) -> void:
	if not is_instance_valid(owner_e):
		return
	var f: int = owner_e.facing
	owner_e.facing = dir
	p.take_hit(owner_e, Moves.get_move(mv))
	owner_e.facing = f
	G.game.fx_spark(p.gx, p.gy + 1, p.gz + 30.0, big, p)


func _open(p, max_z: float) -> bool:
	return is_instance_valid(p) and p.invuln <= 0 and p.gz <= max_z and not (p.state in [G.ST.DEAD, G.ST.KNOCKDOWN, G.ST.AIRBORNE, G.ST.GETUP])


func _physics_process(_d: float) -> void:
	if G.game != null and G.game.ultra_t > 0:
		return
	t += 1
	# le boss est tombé : plus rien ne menace les joueurs
	if not is_instance_valid(owner_e) or owner_e.hp <= 0:
		modulate.a -= 0.08
		if modulate.a <= 0.0:
			queue_free()
		queue_redraw()
		return
	match kind:
		"spear", "coin":
			if t == delay:
				G.shake = maxf(G.shake, 2.5)
				G.game.fx_dust(gx, gy)
				Audio.cue("wood_hit" if kind == "spear" else "metal", -8.0)
				for p in G.game.players:
					if not _open(p, 40.0):
						continue
					var d := Vector2((p.gx - gx) / R.x, (p.gy - gy) / R.y)
					if d.length_squared() < 1.0:
						_strike(p, 1 if p.gx >= gx else -1, "e_rain")
			if kind == "coin":
				_blade_roll()
			if t > delay + 46:
				queue_free()
		"case":
			if t == delay and hot:
				G.shake = maxf(G.shake, 6.0)
				for p in G.game.players:
					if _open(p, 60.0) and p.gx > gx and p.gx < x1:
						_strike(p, 1 if p.gx >= (gx + x1) * 0.5 else -1, "e_jackpot")
			if t > delay + (34 if hot else 0):
				queue_free()
		"volt":
			position.x = G.arena_l
			if t == delay:
				G.shake = maxf(G.shake, 5.0)
				Audio.cue("metal_break", -4.0)
			if t >= delay and t < delay + VOLT_LEN:
				for p in G.game.players:
					if _open(p, 14.0) and not blade_hits.has(p) and p.gy >= band.x and p.gy <= band.y and p.gx > G.arena_l and p.gx < G.arena_r:
						blade_hits.append(p)
						_strike(p, 1 if p.gx >= owner_e.gx else -1, "e_volt")
			if t > delay + VOLT_LEN + 10:
				queue_free()
		"lane":
			position.x = G.arena_l
			if t > delay + 10:
				queue_free()
		"shield":
			_shield_tick()
	queue_redraw()


## La roulette-lame patine sur place un instant, puis roule vers le joueur le plus proche ; on la saute
func _blade_roll() -> void:
	if t < delay:
		return
	if vx == 0.0:
		vx = 1.0 if randf() < 0.5 else -1.0
		var best := 1e9
		for p in G.game.players:
			if is_instance_valid(p) and absf(p.gx - gx) < best:
				best = absf(p.gx - gx)
				vx = 1.0 if p.gx >= gx else -1.0
	if t < delay + 10:
		return
	gx += vx * 3.0
	position.x = roundf(gx)
	if t > delay + 38:
		return
	for p in G.game.players:
		if _open(p, 26.0) and not blade_hits.has(p) and absf(p.gx - gx) < 20.0 and absf(p.gy - gy) < 9.0:
			blade_hits.append(p)
			_strike(p, int(vx), "e_rain")
			Audio.cue("sword", -4.0)


var blade_hits: Array = []


func _shield_tick() -> void:
	gx += vx
	gy += vy
	var b := G.band(clampf(gx, G.arena_l + 12.0, G.arena_r - 12.0), gy)
	var mid_z: float = owner_e.body_h * 0.45
	if sent_by != null or coming_back:
		# il file vers Varron : rattrapé, ou pris en pleine face si un joueur l'a renvoyé
		var spd := 9.5 if sent_by != null else 6.5
		var d := Vector2(owner_e.gx - gx, owner_e.gy - gy)
		if d.length() < 20.0:
			if sent_by != null and is_instance_valid(sent_by) and owner_e.invuln <= 0:
				owner_e.shield_back(sent_by, signf(vx))
			elif not keep:
				owner_e.shield_catch()
			queue_free()
			return
		var v := d.normalized() * spd
		vx = v.x
		vy = v.y
		gz = lerpf(gz, mid_z, 0.1)
	else:
		var bounced := false
		if (gx < G.arena_l + 16.0 and vx < 0.0) or (gx > G.arena_r - 16.0 and vx > 0.0):
			vx = -vx
			bounced = true
		if (gy < b.x + 5.0 and vy < 0.0) or (gy > b.y - 5.0 and vy > 0.0):
			vy = -vy
		if bounced:
			Audio.cue("metal", -4.0)
			G.shake = maxf(G.shake, 2.0)
			G.game.fx_spark(gx, gy + 1, gz, false)
			# à chaque rebond il se recale vers le joueur le plus proche : on ne l'évite pas en restant immobile
			var pl = owner_e.pick_player()
			if pl != null:
				vy = clampf((pl.gy - gy) / maxf(20.0, absf(pl.gx - gx) / absf(vx)), -1.8, 1.8)
		if t > SHIELD_LEN:
			if keep:
				modulate.a -= 0.05
				if modulate.a <= 0.0:
					queue_free()
					return
			else:
				coming_back = true
	if sent_by == null:
		for p in G.game.players:
			if not is_instance_valid(p):
				continue
			# renvoi : un coup porté au bon moment fait repartir le bouclier vers son maître
			if p.state == G.ST.ATTACK and p.move != null and p.move_is_active() and absf(p.gy - gy) < G.DEPTH_TOL + 8.0:
				var hb: Array = p.move_hitbox()
				if gx > hb[0] - 14.0 and gx < hb[1] + 14.0:
					sent_by = p
					keep = false
					modulate.a = 1.0
					G.shake = maxf(G.shake, 5.0)
					p.hitstop = 7
					Audio.cue("metal", 2.0)
					G.game.fx_spark(gx, gy + 1, gz, true)
					G.game.fx_text(gx, gy - 4, 70, "RENVOYÉ !", Color(1.0, 0.85, 0.35))
					return
			if _open(p, 46.0) and absf(p.gx - gx) < 24.0 and absf(p.gy - gy) < G.DEPTH_TOL + 2.0 and t - int(hit_list.get(p, -99)) > 50:
				hit_list[p] = t
				_strike(p, 1 if vx > 0 else -1, "e_shield_hit")
	position = Vector2(roundf(gx), roundf(gy))


# ------------------------------------------------------------------ dessin
func _ring(r: Vector2, c: Color, w := 1.5) -> void:
	var pts := PackedVector2Array()
	for i in 29:
		var a := TAU * i / 28.0
		pts.append(Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_polyline(pts, c, w)


func _disc(r: Vector2, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, c)


func _draw() -> void:
	match kind:
		"spear", "coin":
			_draw_drop()
		"case":
			_draw_case()
		"volt":
			_draw_volt()
		"lane":
			var w := G.arena_r - G.arena_l
			var k := clampf(float(t) / delay, 0.0, 1.0)
			var a := (0.12 + 0.14 * absf(sin(t * 0.35))) * clampf((delay + 10 - t) / 10.0, 0.0, 1.0)
			draw_rect(Rect2(0, 2, w, 24), Color(1.0, 0.16, 0.12, a))
			draw_rect(Rect2(0 if vx > 0 else w * (1.0 - k), 2, w * k, 24), Color(1.0, 0.4, 0.2, a * 0.9))
			# chevrons gravés qui défilent dans le sens de la charge : braise pour Varron, or pour Don Aurelio
			var ar := tex("boss_arrow_gold" if str(owner_e.get("kind")).begins_with("aurelio") else "boss_arrow_red") if is_instance_valid(owner_e) else tex("boss_arrow_red")
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			for i in 9:
				var x := fposmod(i * 76.0 + vx * t * 5.0, w)
				draw_set_transform(Vector2(x, 14), 0.0, Vector2(vx, 0.92))
				draw_texture_rect(ar, Rect2(-11.2, -12, 22.4, 24), false, Color(1, 1, 1, clampf(a * 4.5, 0.0, 1.0)))
			draw_set_transform(Vector2.ZERO)
		"shield":
			if _shield_tex == null:
				_shield_tex = G.load_texture("res://assets/props/jardins_shield.png")
			_disc(Vector2(17, 5), Color(0, 0, 0, 0.35))
			var hot_c := Color(1.0, 0.8, 0.3) if sent_by != null else Color(0.85, 0.9, 1.0)
			for i in 4:
				draw_line(Vector2(-vx * (i + 1) * 2.4, -gz - 14 + i * 9), Vector2(-vx * (i + 4) * 2.6, -gz - 14 + i * 9), Color(hot_c, 0.5 - i * 0.09), 2.0)
			# il tournoie à plat : la largeur varie, il reste lisible comme bouclier
			draw_set_transform(Vector2(0, -gz), t * 0.42 * signf(vx), Vector2(1.0, 1.0))
			draw_texture_rect(_shield_tex, Rect2(-15.5, -19.5, 31, 39), false)
			draw_set_transform(Vector2.ZERO)


const VOLT_LEN := 24


func _draw_volt() -> void:
	var w := G.arena_r - G.arena_l
	var h := band.y - band.x
	var k := clampf(float(t) / delay, 0.0, 1.0)
	if t < delay:
		var pulse := 0.5 + 0.5 * sin(t * (0.2 + 0.4 * k))
		draw_rect(Rect2(0, 1, w, h - 2), Color(0.25, 0.65, 1.0, 0.08 + 0.2 * k * pulse))
		for y in [1.5, h - 1.5]:
			draw_line(Vector2(0, y), Vector2(w, y), Color(0.55, 0.88, 1.0, 0.35 + 0.5 * pulse), 1.5)
		# étincelles qui courent, de plus en plus serrées
		for i in int(4 + 12 * k):
			var q := Vector2(fposmod(i * 97.0 + (t / 4) * 53.0, w), 3.0 + fposmod(i * 31.0 + (t / 4) * 17.0, maxf(4.0, h - 6.0)))
			draw_line(q, q + Vector2(randf_range(-6, 6), randf_range(-9, -2)), Color(0.85, 0.96, 1.0, 0.7), 1.2)
		return
	var a := clampf(float(delay + VOLT_LEN + 10 - t) / 12.0, 0.0, 1.0)
	draw_rect(Rect2(0, 1, w, h - 2), Color(0.45, 0.8, 1.0, 0.38 * a))
	for l in 3:
		var pts := PackedVector2Array()
		var x := 0.0
		var by := h * (l + 0.5) / 3.0
		while x <= w:
			pts.append(Vector2(x, by - randf_range(0.0, 20.0)))
			x += randf_range(14.0, 30.0)
		if pts.size() > 1:
			draw_polyline(pts, Color(0.3, 0.65, 1.0, 0.45 * a), 6.0)
			draw_polyline(pts, Color(0.92, 0.98, 1.0, 0.95 * a), 1.8)


func _draw_drop() -> void:
	var c := Color(1.0, 0.2, 0.15) if kind == "spear" else Color(1.0, 0.76, 0.2)
	if t < delay:
		var k := clampf(float(t) / delay, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(t * (0.25 + 0.5 * k))
		_disc(R, Color(0, 0, 0, 0.12 + 0.2 * k))
		_disc(R * k, Color(c, 0.22 + 0.16 * pulse))
		_ring(R, Color(c, 0.55 + 0.45 * pulse))
	var h := clampf(float(delay - t) / FALL, 0.0, 1.0)
	if h >= 1.0:
		return
	var a := clampf((delay + 46 - t) / 14.0, 0.0, 1.0)
	if kind == "spear":
		# planté dans le sable, il vibre encore un peu
		var tilt := 0.16 + (0.05 * sin(t * 1.1) * clampf((delay + 16 - t) / 16.0, 0.0, 1.0) if t > delay else 0.0)
		draw_set_transform(Vector2(h * 46.0, -h * 330.0), tilt, Vector2.ONE)
		_img("boss_javelin", Vector2(0, 5), Vector2(41, 276) / 3.0, Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO)
	else:
		# roulette-lame : elle tombe en tournoyant, mord le sol dans une gerbe d'étincelles, puis roule en tranchant
		var bite := clampf((t - delay) / 4.0, 0.0, 1.0) * 5.0
		var spin := t * 0.35 if t < delay else (delay * 0.35 + (t - delay) * 0.42 * (vx if vx != 0.0 else 1.0))
		draw_set_transform(Vector2(0, -h * 330.0 - 23.0 + bite), spin, Vector2.ONE)
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		draw_texture_rect(tex("boss_blade"), Rect2(-25, -25, 50, 50), false, Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO)
		if t >= delay:
			for i in 7:
				var q := fposmod(t * 0.13 + i * 0.37, 1.0)
				var d := -(vx if vx != 0.0 else (1.0 if i % 2 == 0 else -1.0))
				var o := Vector2(d * q * (16.0 + 3.0 * i), -sin(q * PI) * (6.0 + 2.5 * (i % 4)))
				draw_line(o, o - Vector2(d * 4.0, -2.0 + 4.0 * q), Color(1.0, 0.9 - 0.4 * q, 0.45, (1.0 - q) * a), 1.5)


## Image Higgsfield (assets/fx) posée sur le point p par le milieu de son bord bas
static var _fx_tex := {}
static func tex(n: String) -> Texture2D:
	if not _fx_tex.has(n):
		_fx_tex[n] = G.load_texture("res://assets/fx/%s.png" % n)
	return _fx_tex[n]


func _img(n: String, p: Vector2, size: Vector2, c := Color.WHITE) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	draw_texture_rect(tex(n), Rect2(p.x - size.x * 0.5, p.y - size.y, size.x, size.y), false, c)


func _draw_case() -> void:
	var w := x1 - gx
	var h := band.y - band.x
	var k := clampf(float(t) / delay, 0.0, 1.0)
	var base := Color(0.78, 0.07, 0.12) if red else Color(0.05, 0.05, 0.09)
	var fade := clampf(t / 8.0, 0.0, 1.0)
	if t < delay:
		draw_rect(Rect2(1, 0, w - 2, h), Color(base, 0.42 * fade))
		var edge := Color(1.0, 0.8, 0.35, 0.8 * fade)
		draw_rect(Rect2(1.5, 0.5, w - 3, h - 1), edge, false, 1.5)
		if hot:
			# la bille tourne : la couleur perdante clignote de plus en plus vite
			var pulse := 0.5 + 0.5 * sin(t * t * 0.006 + t * 0.12)
			draw_rect(Rect2(3, 2, w - 6, h - 4), Color(1.0, 0.75, 0.25, (0.10 + 0.34 * k) * pulse))
		var m := Vector2(w * 0.5, h * 0.5)
		draw_colored_polygon(PackedVector2Array([m + Vector2(0, -12), m + Vector2(14, 0), m + Vector2(0, 12), m + Vector2(-14, 0)]), Color(1.0, 0.82, 0.4, 0.55 * fade if hot else 0.22 * fade))
		return
	# les pics d'or jaillissent du sol sur toute la case, puis se brisent
	var q := t - delay
	var a := clampf((34 - q) / 8.0, 0.0, 1.0)
	draw_rect(Rect2(1, 0, w - 2, h), Color(1.0, 0.8, 0.3, 0.45 * a))
	var st := 0 if q < 3 else (1 if q < 6 else (2 if q < 23 else 3))
	for r in 3:
		# trois rangs, du fond vers l'avant, décalés
		var k2 := 0.62 + 0.14 * r
		var sz := Vector2(256, 360) / 3.0 * k2
		var x: float = w * float([0.36, 0.66, 0.48][r])
		_img("boss_spikes_%d" % st, Vector2(x, h * (0.26 + 0.34 * r)), sz, Color(1, 1, 1, a))
