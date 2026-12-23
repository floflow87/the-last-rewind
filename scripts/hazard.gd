class_name BossHazard
extends Node2D
## ATTAQUES D'ARÈNE DES BOSS : tout est annoncé au sol avant de frapper.
## "spear" : javelot lancé par la foule ; "coin" : pièce d'or géante ; "case" : case de roulette qui explose en or ;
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
		"lane":
			position.x = G.arena_l
			if t > delay + 10:
				queue_free()
		"shield":
			_shield_tick()
	queue_redraw()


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
		"lane":
			var w := G.arena_r - G.arena_l
			var k := clampf(float(t) / delay, 0.0, 1.0)
			var a := (0.12 + 0.14 * absf(sin(t * 0.35))) * clampf((delay + 10 - t) / 10.0, 0.0, 1.0)
			draw_rect(Rect2(0, 2, w, 24), Color(1.0, 0.16, 0.12, a))
			draw_rect(Rect2(0 if vx > 0 else w * (1.0 - k), 2, w * k, 24), Color(1.0, 0.4, 0.2, a * 0.9))
			for i in 9:
				var x := fposmod(i * 76.0 + vx * t * 5.0, w)
				draw_polyline(PackedVector2Array([Vector2(x - vx * 5.0, 6), Vector2(x + vx * 5.0, 14), Vector2(x - vx * 5.0, 22)]), Color(1.0, 0.75, 0.5, a * 3.0), 2.5)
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
		var tilt := 0.16 + (0.05 * sin(t * 1.1) * clampf((delay + 16 - t) / 16.0, 0.0, 1.0) if t > delay else 0.0)
		draw_set_transform(Vector2(h * 46.0, -h * 330.0), tilt, Vector2.ONE)
		draw_rect(Rect2(-1.5, -74, 3, 70), Color(0.42, 0.26, 0.16, a))
		draw_rect(Rect2(-1.5, -74, 1, 70), Color(0.72, 0.5, 0.3, a))
		draw_colored_polygon(PackedVector2Array([Vector2(-4, -16), Vector2(4, -16), Vector2(0, 2)]), Color(0.78, 0.82, 0.88, a))
		draw_colored_polygon(PackedVector2Array([Vector2(-1.5, -74), Vector2(1.5, -74), Vector2(9, -62), Vector2(1.5, -58)]), Color(0.62, 0.1, 0.16, a))
		draw_set_transform(Vector2.ZERO)
	else:
		# pièce géante : elle tombe sur la tranche, tourne, puis se couche
		var spin := absf(cos(t * 0.4)) if t < delay else maxf(0.25, absf(cos((t - delay) * 0.25)))
		var y := -h * 330.0 - 16.0 - (absf(sin((t - delay) * 0.2)) * 12.0 * clampf((delay + 30 - t) / 30.0, 0.0, 1.0) if t > delay else 0.0)
		draw_set_transform(Vector2(0, y), 0.0, Vector2(0.25 + 0.75 * spin, 1.0))
		draw_circle(Vector2.ZERO, 17.0, Color(0.42, 0.22, 0.05, a))
		draw_circle(Vector2.ZERO, 15.5, Color(0.96, 0.7, 0.18, a))
		draw_circle(Vector2.ZERO, 11.5, Color(0.78, 0.48, 0.1, a))
		draw_circle(Vector2(-1, -1), 10.5, Color(1.0, 0.82, 0.34, a))
		draw_colored_polygon(PackedVector2Array([Vector2(0, -8), Vector2(5, -1), Vector2(0, 8), Vector2(-5, -1)]), Color(0.3, 0.85, 0.8, a))
		draw_colored_polygon(PackedVector2Array([Vector2(0, -8), Vector2(0, 8), Vector2(-5, -1)]), Color(0.65, 1.0, 0.95, a))
		draw_set_transform(Vector2.ZERO)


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
	# gerbe d'or
	var e := float(t - delay) / 34.0
	var a := 1.0 - e
	draw_rect(Rect2(1, 0, w - 2, h), Color(1.0, 0.8, 0.3, 0.55 * a))
	for i in 7:
		var x := (i + 0.5) * w / 7.0
		var ph := sin(i * 2.4 + 1.0) * 0.5 + 0.5
		var top := (110.0 + 70.0 * ph) * sin(minf(1.0, e * 2.2) * PI * 0.5) * (1.0 - e * 0.35)
		var y0 := h * (0.2 + 0.7 * fmod(i * 0.37, 1.0))
		var ww := w / 9.0 * (1.0 - e * 0.5)
		draw_colored_polygon(PackedVector2Array([Vector2(x - ww, y0), Vector2(x + ww, y0), Vector2(x + ww * 0.25, y0 - top), Vector2(x - ww * 0.25, y0 - top)]), Color(1.0, 0.66, 0.14, 0.75 * a))
		draw_colored_polygon(PackedVector2Array([Vector2(x - ww * 0.5, y0), Vector2(x + ww * 0.5, y0), Vector2(x, y0 - top * 0.86)]), Color(1.0, 0.95, 0.66, 0.9 * a))
	for i in 12:
		var q := e * 34.0
		var cx := w * fmod(i * 0.293, 1.0) + sin(i * 3.1) * q * 1.2
		var cy := h * fmod(i * 0.41, 1.0) - (5.0 + 2.5 * fmod(i * 0.7, 1.0)) * q + 0.19 * q * q
		draw_circle(Vector2(cx, cy), 3.4, Color(0.55, 0.3, 0.05, a))
		draw_circle(Vector2(cx, cy), 2.4, Color(1.0, 0.86, 0.36, a))
