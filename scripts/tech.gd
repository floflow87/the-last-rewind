class_name Tech
extends Node2D
## ARMES DE LA CITÉ KAIROS : visée laser du Tireur, roquettes de l'Exo (marquées au sol avant de tomber),
## fioles du Laborantin (flaque d'acide, ou soin pour un allié), mines du Voltigeur, rayon du drone Rapace.
## Tout est annoncé au sol avant de frapper.

const GREEN := Color(0.45, 1.0, 0.45)
const ACID_LIFE := 210
const ACID_R := Vector2(38.0, 11.0)
const FALL := 58                 # roquette : préavis avant l'impact
const FUSE := 150                # mine : elle saute seule au bout de ce délai
static var _mine: Texture2D = null

var kind := ""                   # "aim", "rocket", "flask", "heal", "acid", "mine", "zap", "blink"
var who: Enemy = null
var ally: Enemy = null
var t := 0
var gx := 0.0
var gy := 0.0
var gz := 0.0
var vx := 0.0
var vy := 0.0
var vz := 0.0
var from := Vector2.ZERO         # rayon : bouche, relative à la cible
var delay := 0
var fired := false
var shot := 0                    # Pistolero : 0 première balle, 1 seconde
var hits := {}


static func spawn(k: String, e: Enemy, x: float, y: float, z := 0.0) -> Tech:
	var h := Tech.new()
	h.kind = k
	h.who = e
	h.gx = x
	h.gy = y
	h.gz = z
	h.position = Vector2(roundf(x), roundf(y))
	(G.game.ground_fx if k in ["aim", "acid"] else G.game.world).add_child(h)
	return h


## Fiole en cloche vers un point (ou vers un allié à soigner)
func lob(tx: float, ty: float, n: float) -> void:
	vx = (tx - gx) / n
	vy = (ty - gy) / n
	vz = (0.5 * G.GRAV * n * n - gz) / n


func _hit(p: Fighter, m: String, dir := 0.0) -> void:
	if not is_instance_valid(who):
		return
	var f := who.facing
	who.facing = int(dir) if dir != 0.0 else (1 if p.gx >= gx else -1)
	p.take_hit(who, Moves.get_move(m))
	who.facing = f
	G.game.fx_spark(p.gx, p.gy + 1, p.gz + 34.0, true, p)


func _open(p) -> bool:
	return is_instance_valid(p) and p.invuln <= 0 and not (p.state in [G.ST.DEAD, G.ST.KNOCKDOWN, G.ST.AIRBORNE, G.ST.GRABBED])


func _blast(r: Vector2, m: String, h: float) -> void:
	Audio.cue("shotgun", -4.0, 0.3)
	G.shake = maxf(G.shake, 5.0)
	G.game.fx_sheet("explosion", gx, gy + 3, h, randf() < 0.5, false, false, true)
	for p in G.game.players:
		if _open(p) and p.gz < 46.0 and Vector2((p.gx - gx) / r.x, (p.gy - gy) / r.y).length() < 1.0:
			_hit(p, m)


func _physics_process(_d: float) -> void:
	if G.game != null and G.game.ultra_t > 0:
		return
	t += 1
	match kind:
		"aim":
			if not _aim_tick():
				return
		"rocket":
			if t < 0:
				return
			if t == 1:
				Audio.cue("slide", -8.0)
			if t >= FALL:
				_blast(Vector2(38.0, 15.0), "e_rocket", 130.0)
				queue_free()
				return
		"flask", "heal":
			gx += vx
			gy += vy
			gz += vz
			vz -= G.GRAV
			if gz <= 0.0:
				gz = 0.0
				Audio.cue("wood_hit", -6.0)
				if kind == "heal":
					if is_instance_valid(ally) and ally.hp > 0:
						var n := mini(ally.hp_max - ally.hp, roundi(ally.hp_max * 0.35))
						ally.hp += n
						G.game.fx_text(ally.gx, ally.gy, ally.body_h + 10.0, "+%d" % n, GREEN)
					kind = "mist"
					t = 0
				else:
					var a := Tech.spawn("acid", who, gx, clampf(gy, G.band(gx, gy).x + 4, G.band(gx, gy).y - 4))
					a.t = 0
					queue_free()
					return
		"mist":
			if t > 40:
				queue_free()
				return
		"acid":
			if t > ACID_LIFE:
				queue_free()
				return
			for p in G.game.players:
				if t > 8 and _open(p) and p.gz < 8.0 and t - hits.get(p, -99) > 46 and Vector2((p.gx - gx) / ACID_R.x, (p.gy - gy) / ACID_R.y).length() < 1.0:
					hits[p] = t
					_hit(p, "e_acid")
		"mine":
			if gz > 0.0:
				gz = maxf(0.0, gz + vz)
				vz -= G.GRAV
				if gz == 0.0:
					Audio.cue("metal_hit", -8.0)
					G.game.fx_dust(gx, gy)
					t = 0
			else:
				var near := false
				for p in G.game.players:
					near = near or (_open(p) and p.gz < 12.0 and absf(p.gx - gx) < 26.0 and absf(p.gy - gy) < 11.0)
				if near and t > 26 and t < FUSE - 16:
					t = FUSE - 16           # elle s'emballe : un quart de seconde pour s'écarter
				if t >= FUSE:
					_blast(Vector2(46.0, 18.0), "e_rocket", 120.0)
					queue_free()
					return
		"zap":
			if t == 1:
				Audio.cue("shotgun", -10.0, 0.4)
				G.game.fx_spark(gx, gy + 1, 4.0, false)
				for p in G.game.players:
					if _open(p) and p.gz < 40.0 and Vector2((p.gx - gx) / 24.0, (p.gy - gy) / 11.0).length() < 1.0:
						_hit(p, "e_zap")
			if t > 9:
				queue_free()
				return
		"blink":
			if t > 16:
				queue_free()
				return
	position = Vector2(roundf(gx), roundf(gy))
	queue_redraw()


## Le Tireur : son faisceau s'allume, se resserre, puis le coup part sur toute la ligne
func _aim_tick() -> bool:
	var on: bool = is_instance_valid(who) and who.state == G.ST.ATTACK and who.move != null and who.move.name in ["e_snipe", "e_duel"]
	if not fired and not on:
		queue_free()
		return false
	if fired:
		if t > 10:
			queue_free()
			return false
	else:
		gx = who.gx
		gy = who.gy
		if who.mframe > _fire_at():
			fired = true
			t = 0
			Audio.cue("shotgun", -2.0, 0.1)
			G.shake = maxf(G.shake, 4.0)
			for p in G.game.players:
				# sauter, changer de ligne ou se cacher derrière un obstacle suffit
				if _open(p) and p.gz < 30.0 and absf(p.gy - gy) < 9.0 and (p.gx - gx) * who.facing > 0.0 and absf(p.gx - gx) < _reach():
					_hit(p, "e_snipe_hit", who.facing)
	return true


func _fire_at() -> int:
	return who.move.startup + shot * Enemy.DUEL_GAP


func _reach() -> float:
	var d := who.facing
	var x1 := G.arena_r + 20.0 if d > 0 else G.arena_l - 20.0
	for w in get_tree().get_nodes_in_group("wrecks"):
		var b: Array = w.box()
		if gy > b[2] - 5.0 and gy < b[3] + 5.0:
			var near: float = b[0] if d > 0 else b[1]
			if (near - gx) * d > 20.0 and (x1 - near) * d > 0.0:
				x1 = near
	return absf(x1 - gx)


func _ellipse(r: Vector2, c: Color, w := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 29:
		pts.append(Vector2(cos(TAU * i / 28.0) * r.x, sin(TAU * i / 28.0) * r.y))
	if w > 0.0:
		draw_polyline(pts, c, w)
	else:
		draw_colored_polygon(pts.slice(0, 28), c)


func _draw() -> void:
	match kind:
		"aim":
			if not is_instance_valid(who) or (not fired and who.move == null):
				return               # interrompue en plein tir : plus de visée
			var d := float(who.facing)
			var colt := who.kind == "cowboy"      # une vraie balle : trait de poudre, pas de laser vert
			var tint := Color(1.0, 0.72, 0.3) if colt else GREEN
			var z: float = (-69.0 if colt else -61.0) * who.vis_scale
			var x0: float = d * (60.0 if colt else 100.0) * who.vis_scale
			var x1 := d * _reach()
			if (x1 - x0) * d <= 0.0:
				return
			if fired:
				var k := 1.0 - t / 10.0
				draw_line(Vector2(x0, z), Vector2(x1, z), Color(tint, 0.45 * k), 9.0 * k)
				draw_line(Vector2(x0, z), Vector2(x1, z), Color(0.95, 1.0, 0.92, k), 3.0 * k)
				draw_rect(Rect2(minf(x0, x1), -6, absf(x1 - x0), 12), Color(tint, 0.25 * k))
			else:
				var k := clampf(1.0 - float(_fire_at() - who.mframe) / (who.move.startup if shot == 0 else 26), 0.0, 1.0)
				var c := Color(1.0, 0.22, 0.16) if k > 0.7 else tint
				var hw := lerpf(15.0, 6.0, k)
				var a := 0.12 + 0.3 * k + (0.2 if k > 0.7 and int(who.mframe / 3.0) % 2 == 0 else 0.0)
				draw_rect(Rect2(minf(x0, x1), -hw, absf(x1 - x0), hw * 2.0), Color(c, a * 0.5))
				for s in [-1.0, 1.0]:
					draw_line(Vector2(x0, s * hw), Vector2(x1, s * hw), Color(c, minf(1.0, a * 1.7)), 1.0)
				draw_line(Vector2(x0, z), Vector2(x1, z), Color(c, 0.45 + 0.4 * k), 1.0)
		"rocket":
			if t < 0:
				return
			var k := clampf(float(t) / FALL, 0.0, 1.0)
			_ellipse(Vector2(38, 15), Color(1.0, 0.2, 0.12, 0.10 + 0.22 * k))
			_ellipse(Vector2(38, 15), Color(1.0, 0.35, 0.2, 0.5 + 0.4 * k), 1.5)
			_ellipse(Vector2(38, 15) * (1.0 - k), Color(1.0, 0.85, 0.5, 0.9), 1.5)
			if k > 0.62:
				var z := -330.0 * (1.0 - (k - 0.62) / 0.38)
				draw_line(Vector2(0, z - 60), Vector2(0, z - 20), Color(1.0, 0.7, 0.3, 0.5), 5.0)
				draw_rect(Rect2(-3.5, z - 24, 7, 17), Color(0.86, 0.89, 0.9))
				draw_rect(Rect2(-3.5, z - 24, 2, 17), Color(0.58, 0.63, 0.68))
				draw_colored_polygon(PackedVector2Array([Vector2(-3.5, z - 7), Vector2(3.5, z - 7), Vector2(0, z)]), Color(0.4, 0.95, 0.45))
				draw_colored_polygon(PackedVector2Array([Vector2(-7, z - 26), Vector2(7, z - 26), Vector2(3, z - 18), Vector2(-3, z - 18)]), Color(0.25, 0.28, 0.33))
		"flask", "heal":
			_ellipse(Vector2(5, 2), Color(0, 0, 0, 0.35))
			draw_set_transform(Vector2(0, -gz), t * 0.4, Vector2.ONE)
			draw_circle(Vector2.ZERO, 7.5, Color(GREEN, 0.3))
			draw_circle(Vector2.ZERO, 4.5, Color(0.35, 0.95, 0.4))
			draw_circle(Vector2(-1.3, -1.3), 1.6, Color(0.92, 1.0, 0.9))
			draw_rect(Rect2(-1.5, -9, 3, 5), Color(0.75, 0.88, 0.85))
			draw_set_transform(Vector2.ZERO)
		"mist":
			var k := t / 40.0
			for i in 9:
				var a := i * 2.4
				draw_circle(Vector2(cos(a) * 20.0, -12.0 - i * 8.0 - k * 34.0), 3.0 * (1.0 - k), Color(GREEN, 0.8 * (1.0 - k)))
			_ellipse(Vector2(26, 8) * (0.5 + k), Color(GREEN, 0.7 * (1.0 - k)), 2.0)
		"acid":
			var k := clampf(t / 9.0, 0.0, 1.0) * clampf((ACID_LIFE - t) / 30.0, 0.0, 1.0)
			_ellipse(ACID_R * (0.6 + 0.4 * k) + Vector2(4, 2), Color(0.05, 0.2, 0.08, 0.55 * k))
			_ellipse(ACID_R * (0.6 + 0.4 * k), Color(0.32, 0.85, 0.25, 0.6 * k))
			_ellipse(ACID_R * 0.62 * k, Color(0.68, 1.0, 0.42, 0.55 * k))
			for i in 7:                                   # bulles qui montent et crèvent
				var u := fmod(t * 0.022 + i * 0.37, 1.0)
				var b := Vector2(sin(i * 2.7) * ACID_R.x * 0.75, cos(i * 1.9) * ACID_R.y * 0.6)
				draw_arc(b + Vector2(0, -u * 9.0), 1.2 + u * 2.4, 0, TAU, 10, Color(0.88, 1.0, 0.7, k * (1.0 - u)), 1.0)
		"mine":
			if _mine == null:
				_mine = G.load_texture("res://assets/props/kairos_mine.png")
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_ellipse(Vector2(11, 4), Color(0, 0, 0, 0.4))
			if gz <= 0.0:
				var fast := t > FUSE - 45
				var on := int(t / (3.0 if fast else 9.0)) % 2 == 0
				_ellipse(Vector2(46, 18), Color(1.0, 0.25, 0.15, 0.5 if on else 0.2), 1.5)
				if on:
					_ellipse(Vector2(46, 18), Color(1.0, 0.25, 0.15, 0.14))
			var h := 22.0 * _mine.get_height() / _mine.get_width()
			draw_texture_rect(_mine, Rect2(-11, 3 - h - gz, 22, h), false)
		"zap":
			var k := 1.0 - t / 9.0
			draw_line(from, Vector2.ZERO, Color(GREEN, 0.5 * k), 8.0 * k)
			draw_line(from, Vector2.ZERO, Color(0.96, 1.0, 0.94, k), 3.0 * k)
			_ellipse(Vector2(24, 11) * (1.3 - 0.3 * k), Color(GREEN, 0.7 * k), 2.0)
		"blink":
			var k := 1.0 - t / 16.0
			draw_rect(Rect2(-16.0 * k * 0.5, -96, 16.0 * k, 96), Color(GREEN, 0.6 * k))
			draw_rect(Rect2(-5.0 * k * 0.5, -104, 5.0 * k, 104), Color(0.95, 1.0, 0.93, k))
			_ellipse(Vector2(26, 9) * (1.4 - k * 0.7), Color(GREEN, k), 2.0)
