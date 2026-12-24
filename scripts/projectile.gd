class_name Projectile
extends Node2D
## OBJETS LANCÉS (Néon-Boulevard) : le cocktail Molotov du punk (arc, puis flaque de feu qui brûle),
## et le couteau du Surineur qui s'envole quand il tombe la première fois.

const FIRE_LIFE := 150
const FIRE_R := Vector2(40.0, 12.0)
const R_TIRE := 21.0
static var _tire_tex: Texture2D = null        # rayon du pneu de la Reine

var kind := "molotov"        # "molotov", "fire", "knife", "tire" (pneu de la Reine), "crate", "splinters", "wave" (Bas-Port)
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
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # image HD lissée
	gx = x
	gy = y
	vx = dir * 4.4
	owner_e = by
	t = -30 - delay
	_place()


## Le Bas-Port : caisse lancée par le Débardeur, en arc ; elle éclate en planches là où elle tombe
static var _crate_tex: Texture2D = null
const CRATE_R := Vector2(30.0, 12.0)


func crate_to(x: float, y: float, z: float, tx: float, ty: float, by) -> void:
	throw_to(x, y, z, tx, ty, by)
	kind = "crate"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var n := 46.0
	vx = (tx - x) / n
	vy = (ty - y) / n
	vz = (0.5 * G.GRAV * n * n - z) / n


## Les Jardins : filet du Rétiaire ; il s'ouvre en vol et colle sur le premier joueur touché
static var _net_tex: Texture2D = null
var netted = null


func net_to(x: float, y: float, z: float, tx: float, ty: float, by) -> void:
	throw_to(x, y, z, tx, ty, by)
	kind = "net"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var n := 34.0
	vx = (tx - x) / n
	vy = (ty - y) / n
	vz = (0.5 * G.GRAV * n * n - z + 14.0) / n


## Onde de choc de l'ancre du Capitaine Sel : elle file au ras du sol, on la saute
func wave_from(x: float, y: float, dir: int, by) -> void:
	kind = "wave"
	gx = x
	gy = y
	vx = dir * 4.2
	owner_e = by
	_place()


## Carte de la Croupière : file droit devant, s'arrête sur les obstacles ; on l'évite en profondeur ou d'un saut
const CARD_HOP := 34.0
var volt := false            # onde électrique du rail
var gold := false            # onde du poing d'or de Don Aurelio


func card_from(x: float, y: float, z: float, dir: int, drift: float, by) -> void:
	kind = "card"
	gx = x
	gy = y
	gz = z
	vx = dir * 5.6
	vy = drift
	owner_e = by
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
				gy = clampf(gy, G.band(gx, gy).x + 4, G.band(gx, gy).y - 4)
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
		"crate":
			gx += vx
			gy += vy
			gz += vz
			vz -= G.GRAV
			if gz <= 0.0:
				gz = 0.0
				gy = clampf(gy, G.band(gx, gy).x + 4, G.band(gx, gy).y - 4)
				G.shake = maxf(G.shake, 3.0)
				Audio.cue("wood_hit", -2.0)
				G.game.fx_dust(gx - 10, gy)
				G.game.fx_dust(gx + 10, gy)
				if is_instance_valid(owner_e):
					for p in G.game.players:
						if not is_instance_valid(p) or p.invuln > 0 or p.gz > 30 or p.state in [G.ST.DEAD, G.ST.KNOCKDOWN, G.ST.AIRBORNE]:
							continue
						var dx: float = (p.gx - gx) / CRATE_R.x
						var dy: float = (p.gy - gy) / CRATE_R.y
						if dx * dx + dy * dy < 1.0:
							var f: int = owner_e.facing
							owner_e.facing = 1 if p.gx >= gx else -1
							p.take_hit(owner_e, Moves.get_move("e_crate_hit"))
							owner_e.facing = f
							G.game.fx_spark(p.gx, p.gy + 1, 24, true, p)
				# planches qui volent
				kind = "splinters"
				t = 0
				for i in 7:
					hit_list.append([randf_range(-8, 8), randf_range(-20, -4), randf_range(-2.4, 2.4), randf_range(2.0, 4.5), randf() * TAU])
		"splinters":
			for b in hit_list:
				b[0] += b[2]
				b[1] -= b[3]
				b[3] -= G.GRAV
				if b[1] > 0.0:
					b[1] = 0.0
					b[2] *= 0.6
					b[3] = -b[3] * 0.3
			if t > 70:
				queue_free()
				return
		"net":
			gx += vx
			gy += vy
			gz += vz
			vz -= G.GRAV
			if is_instance_valid(owner_e) and t > 8:
				for p in G.game.players:
					if not is_instance_valid(p) or p.invuln > 0 or p.state in [G.ST.DEAD, G.ST.KNOCKDOWN, G.ST.AIRBORNE]:
						continue
					if absf(p.gx - gx) < 24.0 and absf(p.gy - gy) < G.DEPTH_TOL + 4 and gz < p.gz + p.body_h and gz + 34.0 > p.gz:
						var f: int = owner_e.facing
						owner_e.facing = 1 if vx > 0 else -1
						p.take_hit(owner_e, Moves.get_move("e_net_hit"))
						owner_e.facing = f
						netted = p
						kind = "netted"
						t = 0
						Audio.cue("wood_hit", -8.0)
						break
			if kind == "net" and gz <= 0.0:
				gz = 0.0
				kind = "netdown"
				t = 0
		"netted":
			# pris dans les mailles : le filet le suit tant qu'il est sonné
			if not is_instance_valid(netted) or netted.state != G.ST.HITSTUN:
				kind = "netdown"
				t = 0
			else:
				gx = netted.gx
				gy = netted.gy + 1.0
				gz = netted.gz
		"netdown":
			modulate.a = 1.0 - clampf((t - 20) / 25.0, 0.0, 1.0)
			if t > 45:
				queue_free()
				return
		"card":
			gx += vx
			gy += vy
			if is_instance_valid(owner_e):
				for p in G.game.players:
					if not is_instance_valid(p) or p.invuln > 0 or p.gz > CARD_HOP or p.state in [G.ST.DEAD, G.ST.KNOCKDOWN, G.ST.AIRBORNE]:
						continue
					if absf(p.gx - gx) < 14.0 and absf(p.gy - gy) < G.DEPTH_TOL:
						var f: int = owner_e.facing
						owner_e.facing = 1 if vx > 0 else -1
						p.take_hit(owner_e, Moves.get_move("e_card_hit"))
						owner_e.facing = f
						G.game.fx_spark(p.gx, p.gy + 1, p.gz + 44.0, false, p)
						queue_free()
						return
			for w in get_tree().get_nodes_in_group("wrecks"):
				var b: Array = w.box()
				if gx > b[0] and gx < b[1] and gy > b[2] - 3.0 and gy < b[3] + 3.0:
					G.game.fx_spark(gx, gy + 1, gz, false)
					queue_free()
					return
			var cb := G.band(gx, gy)
			if gx > G.arena_r + 30 or gx < G.arena_l - 30 or gy < cb.x - 4 or gy > cb.y + 8:
				queue_free()
				return
		"wave":
			gx += vx
			if t % 4 == 0:
				G.game.fx_dust(gx, gy)
			if is_instance_valid(owner_e):
				for p in G.game.players:
					if not is_instance_valid(p) or p in hit_list or p.invuln > 0 or p.gz > 12.0 or p.state in [G.ST.DEAD, G.ST.KNOCKDOWN, G.ST.AIRBORNE]:
						continue
					if absf(p.gx - gx) < 16.0 and absf(p.gy - gy) < G.DEPTH_TOL + 10:
						hit_list.append(p)
						var f: int = owner_e.facing
						owner_e.facing = 1 if vx > 0 else -1
						p.take_hit(owner_e, Moves.get_move("e_wave"))
						owner_e.facing = f
						G.game.fx_spark(p.gx, p.gy + 1, 14, true, p)
			if t > 90 or gx > G.arena_r + 40 or gx < G.arena_l - 40:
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
		"card":
			draw_rect(Rect2(-5, -1, 10, 2), Color(0, 0, 0, 0.35))
			var flip := 0.35 + 0.65 * absf(cos(t * 0.5))            # elle tournoie : on la voit de face puis de tranche
			var cx := -gz
			draw_line(Vector2(-signf(vx) * 22.0, cx), Vector2(0, cx), Color(1.0, 0.85, 0.4, 0.35), 2.0)
			draw_set_transform(Vector2(0, cx), t * 0.35 * signf(vx), Vector2(1.0, flip))
			draw_rect(Rect2(-5.5, -4.0, 11, 8), Color(0.16, 0.08, 0.05))
			draw_rect(Rect2(-4.5, -3.0, 9, 6), Color(0.98, 0.78, 0.26))
			draw_rect(Rect2(-4.5, -3.0, 9, 1.5), Color(1.0, 0.94, 0.62))
			draw_rect(Rect2(-1.0, -1.0, 2, 2), Color(0.55, 0.1, 0.15))
			draw_set_transform(Vector2.ZERO)
		"crate", "splinters":
			if _crate_tex == null:
				_crate_tex = G.load_texture("res://assets/props/port_crate.png")
			if kind == "splinters":
				var k := clampf(1.0 - (t - 40) / 30.0, 0.0, 1.0)
				for b in hit_list:
					draw_set_transform(Vector2(b[0], b[1]), b[4] + t * b[2] * 0.08, Vector2.ONE)
					draw_rect(Rect2(-6, -1.5, 12, 3), Color(0.55, 0.36, 0.2, k))
					draw_rect(Rect2(-6, -1.5, 12, 1), Color(0.75, 0.55, 0.32, k))
				draw_set_transform(Vector2.ZERO)
				return
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.35))
			draw_circle(Vector2.ZERO, 13.0, Color(0, 0, 0, 0.35))
			var cw := 30.0
			var ch := cw * _crate_tex.get_height() / _crate_tex.get_width()
			draw_set_transform(Vector2(0, -gz - ch * 0.5), t * 0.12 * signf(vx), Vector2.ONE)
			draw_texture_rect(_crate_tex, Rect2(-cw * 0.5, -ch * 0.5, cw, ch), false)
			draw_set_transform(Vector2.ZERO)
		"net", "netted", "netdown":
			if _net_tex == null:
				_net_tex = G.load_texture("res://assets/props/net.png")
			var asp := float(_net_tex.get_height()) / _net_tex.get_width()
			var nw := 30.0 + 40.0 * clampf(t / 16.0, 0.0, 1.0)
			var nh := nw * asp
			var nc := Vector2(0, -gz - 17.0)
			if kind == "netted":
				nw = 58.0 + sin(t * 0.9) * 2.5
				nh = 88.0
				nc = Vector2(0, -gz - 42.0)
			elif kind == "netdown":
				nw = 70.0
				nh = 16.0
				nc = Vector2(0, -6.0)
			else:
				draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.3))
				draw_circle(Vector2.ZERO, nw * 0.4, Color(0, 0, 0, 0.3))
				draw_set_transform(Vector2.ZERO)
			draw_texture_rect(_net_tex, Rect2(nc.x - nw * 0.5, nc.y - nh * 0.5, nw, nh), false)
		"wave":
			# vague d'écume et de gravats qui file au ras du quai
			var k := clampf((90 - t) / 20.0, 0.0, 1.0)
			var dir := signf(vx)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.4))
			draw_circle(Vector2.ZERO, 18.0, Color(0, 0, 0, 0.25 * k))
			draw_set_transform(Vector2.ZERO)
			if gold:
				# le poing d'or : les pics (Higgsfield) crèvent le sol l'un après l'autre derrière le front de l'onde
				texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				for i in [2, 1, 0]:
					var sk: float = [0.6, 0.62, 0.46][i] * (0.92 + 0.08 * sin(t * 0.7 + i * 2.0))
					var sz := Vector2(256, 360) / 3.0 * sk
					var n := "boss_spikes_1" if i == 0 else "boss_spikes_0"
					draw_texture_rect(BossHazard.tex(n), Rect2(-dir * i * 24.0 - sz.x * 0.5, 3.0 - sz.y, sz.x, sz.y), false, Color(1, 1, 1, k * (1.0 - i * 0.2)))
				return
			if volt:
				for l in 2:
					var arc := PackedVector2Array()
					for i in 7:
						arc.append(Vector2(-dir * i * 9.0, -randf_range(1.0, 26.0 - i * 3.0)))
					draw_polyline(arc, Color(0.3, 0.65, 1.0, 0.5 * k), 5.0)
					draw_polyline(arc, Color(0.92, 0.98, 1.0, 0.95 * k), 1.6)
				return
			for i in 6:
				var u := i / 5.0
				var h := (18.0 - u * 10.0) * (0.8 + 0.2 * sin(t * 0.6 + i))
				var x0 := -dir * u * 22.0
				var pts := PackedVector2Array([Vector2(x0 - 5, 0), Vector2(x0 + 5, 0), Vector2(x0 + dir * 3, -h)])
				draw_colored_polygon(pts, Color(0.75, 0.92, 0.95, (0.75 - u * 0.5) * k))
			draw_line(Vector2(-dir * 26, 0), Vector2(dir * 6, 0), Color(1, 1, 1, 0.8 * k), 2.0)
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
				_draw_tire_warning(dir)
				return
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.3))
			draw_circle(Vector2.ZERO, R_TIRE, Color(0, 0, 0, 0.35))
			# pneu (image Higgsfield HD) qui roule : il tourne d'un angle égal à la distance parcourue / rayon
			if _tire_tex == null:
				_tire_tex = G.load_texture("res://assets/props/tire_hd.png")
			draw_set_transform(Vector2(0, -R_TIRE - gz), gx / R_TIRE, Vector2.ONE)
			draw_texture_rect(_tire_tex, Rect2(-R_TIRE, -R_TIRE, R_TIRE * 2.0, R_TIRE * 2.0), false)
			draw_set_transform(Vector2.ZERO)
		"knife":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.35))
			draw_circle(Vector2.ZERO, 3.0, Color(0, 0, 0, 0.3))
			var a := t * 0.6 if gz > 0.0 else 0.2
			draw_set_transform(Vector2(0, -gz - 2), a, Vector2.ONE)
			draw_rect(Rect2(-6, -1, 7, 2), Color(0.85, 0.88, 0.95))
			draw_rect(Rect2(1, -1.5, 4, 3), Color(0.25, 0.15, 0.1))
			draw_set_transform(Vector2.ZERO)


## Préavis d'un pneu : sur sa ligne, au bord de l'arène, une bande rouge balaie le sol, trois chevrons
## lumineux défilent dans le sens du pneu et un panneau « ! » pulse ; tout s'intensifie juste avant l'arrivée
func _draw_tire_warning(dir: float) -> void:
	var near := clampf(1.0 - (-t) / 30.0, 0.0, 1.0)      # 0 au début, 1 quand le pneu entre
	var pulse := 0.5 + 0.5 * sin(t * (0.35 + 0.35 * near))
	var red := Color(1.0, 0.18, 0.14)
	var x0 := dir * 62.0
	# bande au sol sur toute la ligne du pneu (écrasée en profondeur), qui se remplit vers l'avant
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 0.3))
	var lane := 320.0 * (0.5 + 0.5 * near)
	var n := 24
	for k in n:
		var f := float(k) / n
		var a := (0.07 + 0.13 * pulse) * pow(1.0 - f, 1.6) * (0.6 + 0.4 * near)
		var xa := x0 + dir * lane * f
		var xb := x0 + dir * lane * (f + 1.0 / n)
		draw_rect(Rect2(minf(xa, xb), -7.0, absf(xb - xa), 14.0), Color(red, a))
		draw_rect(Rect2(minf(xa, xb), -3.0, absf(xb - xa), 6.0), Color(1.0, 0.45, 0.3, a * 0.8))
	draw_set_transform(Vector2.ZERO)
	# trois chevrons qui défilent dans le sens du pneu, avec halo
	var cy := -R_TIRE
	for i in 3:
		var ph := fmod(float(-t) * 0.9 + i * 12.0, 36.0)
		var cx := x0 + dir * (ph + 4.0)
		var a := (1.0 - ph / 36.0) * (0.55 + 0.45 * pulse)
		var w := 9.0 + 3.0 * near
		var hgt := 13.0 + 4.0 * near
		draw_set_transform(Vector2(cx, cy), 0.0, Vector2(dir, 1.0))
		draw_texture_rect(BossHazard.tex("boss_arrow_red"), Rect2(-w, -hgt, w * 2.0, hgt * 2.0), false, Color(1.0, 0.85 + 0.15 * pulse, 0.85 + 0.15 * pulse, a))
		draw_set_transform(Vector2.ZERO)
	# panneau « ! » au-dessus de la ligne
	var sc := 1.0 + 0.15 * pulse * near
	var sp := Vector2(x0 + dir * 8.0, cy - 32.0)
	draw_circle(sp, 9.5 * sc, Color(red, 0.25 + 0.2 * pulse))
	draw_circle(sp, 7.5 * sc, Color(0.1, 0.02, 0.04, 0.9))
	draw_arc(sp, 7.5 * sc, 0, TAU, 20, Color(1.0, 0.3, 0.22, 0.9), 1.3, true)
	draw_rect(Rect2(sp + Vector2(-1.1, -4.6) * sc, Vector2(2.2, 6.0) * sc), Color(1.0, 0.85, 0.8))
	draw_rect(Rect2(sp + Vector2(-1.1, 2.6) * sc, Vector2(2.2, 2.0) * sc), Color(1.0, 0.85, 0.8))
