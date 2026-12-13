class_name Projectile
extends Node2D
## OBJETS LANCÉS (Néon-Boulevard) : le cocktail Molotov du punk (arc, puis flaque de feu qui brûle),
## et le couteau du Surineur qui s'envole quand il tombe la première fois.

const FIRE_LIFE := 150
const FIRE_R := Vector2(40.0, 12.0)
const R_TIRE := 21.0        # rayon du pneu de la Reine

var kind := "molotov"        # "molotov", "fire", "knife" ou "tire" (pneu de la Reine)
var hit_list: Array = []     # pneu : joueurs déjà renversés
var gx := 0.0
var gy := 0.0
var gz := 0.0
var vx := 0.0
var vy := 0.0
var vz := 0.0
var t := 0
var owner_e = null           # le lanceur (pour les dégâts du feu)
var painted := false         # flammes au sol peintes (celles de l'ultra de Walker) au lieu des flammes dessinées
var burned: Dictionary = {}  # joueur -> image de la dernière brûlure


## Bouteille lancée de (x, y, z) vers le point (tx, ty), en arc
func throw_to(x: float, y: float, z: float, tx: float, ty: float, by) -> void:
	kind = "molotov"
	gx = x
	gy = y
	gz = z
	owner_e = by
	var n := 42.0                       # durée du vol
	vx = (tx - x) / n
	vy = (ty - y) / n
	vz = (0.5 * G.GRAV * n * n - z) / n
	_place()


## Pneu lâché par la Reine Châssis : il roule tout droit d'un bord de l'arène à l'autre, après un court préavis
func roll_from(x: float, y: float, dir: int, by, delay: int) -> void:
	kind = "tire"
	gx = x
	gy = y
	vx = dir * 4.4
	owner_e = by
	t = -30 - delay
	_place()


func knife_from(x: float, y: float, dir: int) -> void:
	kind = "knife"
	gx = x
	gy = y
	gz = 40.0
	vx = dir * randf_range(1.2, 2.0)
	vz = 4.5
	_place()


func _place() -> void:
	position = Vector2(roundf(gx), roundf(gy))


func _physics_process(_d: float) -> void:
	if G.game != null and G.game.ultra_t > 0:
		return
	t += 1
	match kind:
		"molotov":
			gx += vx
			gy += vy
			gz += vz
			vz -= G.GRAV
			if gz <= 0.0:
				# la bouteille éclate : la flaque de feu s'étale
				kind = "fire"
				gz = 0.0
				t = 0
				gy = clampf(gy, G.FLOOR_TOP + 4, G.FLOOR_BOTTOM - 4)
				G.shake = maxf(G.shake, 2.0)
				G.game.fx_spark(gx, gy, 6, true)
				Audio.cue("wood_hit", -4.0)
				_spread_flames()
		"fire":
			if t > FIRE_LIFE:
				queue_free()
				return
			if is_instance_valid(owner_e) and t > 6:
				for p in G.game.players:
					if not is_instance_valid(p) or p.invuln > 0 or p.gz > 8 or p.state in [G.ST.DEAD, G.ST.KNOCKDOWN, G.ST.AIRBORNE]:
						continue
					var dx: float = (p.gx - gx) / FIRE_R.x
					var dy: float = (p.gy - gy) / FIRE_R.y
					if dx * dx + dy * dy < 1.0 and t - burned.get(p, -99) > 40:
						burned[p] = t
						var f: int = owner_e.facing
						owner_e.facing = 1 if p.gx >= gx else -1
						p.take_hit(owner_e, Moves.get_move("e_fire"))
						owner_e.facing = f
						G.game.fx_spark(p.gx, p.gy + 1, 20, false, p)
		"tire":
			if t < 0:
				_place()
				queue_redraw()
				return
			gx += vx
			gz = absf(sin(t * 0.21)) * 3.0     # petits rebonds
			if t % 7 == 0:
				G.game.fx_dust(gx - signf(vx) * 10, gy)
			if is_instance_valid(owner_e):
				for p in G.game.players:
					if not is_instance_valid(p) or p in hit_list or p.invuln > 0 or p.gz > R_TIRE * 1.4 or p.state in [G.ST.DEAD, G.ST.KNOCKDOWN, G.ST.AIRBORNE]:
						continue
					if absf(p.gx - gx) < R_TIRE + 4.0 and absf(p.gy - gy) < G.DEPTH_TOL + 2:
						hit_list.append(p)
						var f: int = owner_e.facing
						owner_e.facing = 1 if vx > 0 else -1
						p.take_hit(owner_e, Moves.get_move("e_tire"))
						owner_e.facing = f
						G.game.fx_spark(p.gx, p.gy + 1, 20, true, p)
						if "--queentest" in OS.get_cmdline_user_args(): print("[reine] pneu touche j%d" % p.pidx)
			if (vx > 0 and gx > G.arena_r + 60) or (vx < 0 and gx < G.arena_l - 60):
				queue_free()
				return
		"knife":
			gx += vx
			gz += vz
			vz -= G.GRAV
			if gz <= 0.0:
				gz = 0.0
				if absf(vz) > 2.0:
					vz = -vz * 0.35
					vx *= 0.5
				else:
					vz = 0.0
					vx = 0.0
			if t > 150:
				modulate.a = 1.0 - (t - 150) / 40.0
				if t > 190:
					queue_free()
					return
	_place()
	queue_redraw()


## La flaque s'embrase avec les flammes au sol de l'ultra de Walker, réparties dans l'ellipse de dégâts
func _spread_flames() -> void:
	if not FileAccess.file_exists("res://assets/fx/ground_fire.json"):
		return
	painted = true
	var pts := [[0.0, 0.0], [-0.55, -0.35], [0.55, -0.35], [-0.6, 0.4], [0.6, 0.4], [-0.15, 0.6], [0.2, -0.65], [-0.9, 0.0], [0.9, 0.0]]
	for i in pts.size():
		var q = pts[i]
		var delay := i * 2
		var h := randf_range(38.0, 52.0) * (1.0 - absf(q[0]) * 0.3)
		G.game._ground_fire(gx + q[0] * FIRE_R.x * 0.85 + randf_range(-3, 3), gy + q[1] * FIRE_R.y, h, FIRE_LIFE - delay - randi_range(0, 20), delay)


func _draw() -> void:
	match kind:
		"molotov":
			# ombre, bouteille qui tournoie, mèche allumée
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.35))
			draw_circle(Vector2.ZERO, 4.0, Color(0, 0, 0, 0.35))
			var a := t * 0.45
			draw_set_transform(Vector2(0, -gz), a, Vector2.ONE)
			draw_rect(Rect2(-2.5, -5, 5, 9), Color(0.35, 0.55, 0.3))
			draw_rect(Rect2(-1.2, -8, 2.4, 3), Color(0.8, 0.75, 0.6))
			var fl := 1.0 + 0.3 * sin(t * 1.3)
			draw_circle(Vector2(0, -9.5), 2.4 * fl, Color(1.0, 0.55, 0.1, 0.9))
			draw_circle(Vector2(0, -9.5), 1.2 * fl, Color(1.0, 0.95, 0.6))
			draw_set_transform(Vector2.ZERO)
		"fire":
			var k := clampf(t / 8.0, 0.0, 1.0) * clampf((FIRE_LIFE - t) / 30.0, 0.0, 1.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, FIRE_R.y / FIRE_R.x))
			draw_circle(Vector2.ZERO, FIRE_R.x * k, Color(1.0, 0.35, 0.05, 0.22 * k))
			draw_circle(Vector2.ZERO, FIRE_R.x * 0.7 * k, Color(1.0, 0.55, 0.1, 0.3 * k))
			draw_set_transform(Vector2.ZERO)
			if painted:
				return
			# langues de flamme qui dansent
			for i in 11:
				var u := (i - 5) / 5.0
				var px := u * FIRE_R.x * 0.85 * k
				var py := sin(i * 2.1) * FIRE_R.y * 0.6
				var h := (16.0 + 10.0 * sin(t * 0.37 + i * 1.7)) * k * (1.0 - absf(u) * 0.45)
				var w := 4.0 * k
				var pts := PackedVector2Array([Vector2(px - w, py), Vector2(px + w, py), Vector2(px + sin(t * 0.3 + i) * 2.0, py - h)])
				draw_colored_polygon(pts, Color(1.0, 0.5 + 0.2 * sin(t * 0.5 + i), 0.08, 0.85))
				var pin := PackedVector2Array([Vector2(px - w * 0.5, py), Vector2(px + w * 0.5, py), Vector2(px, py - h * 0.55)])
				draw_colored_polygon(pin, Color(1.0, 0.92, 0.5, 0.9))
		"tire":
			var dir := signf(vx)
			if t < 0:
				# préavis : chevron rouge qui clignote au bord de l'arène, sur la ligne du pneu
				if (t / 5) % 2 == 0:
					var mx := dir * 44.0
					draw_colored_polygon(PackedVector2Array([Vector2(mx, -34), Vector2(mx + dir * 16, -22), Vector2(mx, -10)]), Color(1.0, 0.25, 0.2, 0.9))
				return
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.3))
			draw_circle(Vector2.ZERO, R_TIRE, Color(0, 0, 0, 0.35))
			draw_set_transform(Vector2(0, -R_TIRE - gz), gx / R_TIRE, Vector2(R_TIRE / 13.0, R_TIRE / 13.0))
			draw_circle(Vector2.ZERO, 13.0, Color(0.07, 0.07, 0.08))
			draw_arc(Vector2.ZERO, 11.0, 0, TAU, 24, Color(0.2, 0.19, 0.2), 3.0)
			for i in 10:
				var a := TAU * i / 10.0
				draw_line(Vector2(cos(a), sin(a)) * 10.0, Vector2(cos(a), sin(a)) * 13.0, Color(0.16, 0.15, 0.16), 2.0)
			draw_circle(Vector2.ZERO, 5.5, Color(0.55, 0.55, 0.6))
			draw_circle(Vector2.ZERO, 2.2, Color(0.25, 0.25, 0.28))
			for i in 5:
				var a := TAU * i / 5.0
				draw_circle(Vector2(cos(a), sin(a)) * 3.8, 0.8, Color(0.85, 0.85, 0.9))
			draw_set_transform(Vector2.ZERO)
		"knife":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.35))
			draw_circle(Vector2.ZERO, 3.0, Color(0, 0, 0, 0.3))
			var a := t * 0.6 if gz > 0.0 else 0.2
			draw_set_transform(Vector2(0, -gz - 2), a, Vector2.ONE)
			draw_rect(Rect2(-6, -1, 7, 2), Color(0.85, 0.88, 0.95))
			draw_rect(Rect2(1, -1.5, 4, 3), Color(0.25, 0.15, 0.1))
			draw_set_transform(Vector2.ZERO)
