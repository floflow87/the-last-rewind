class_name Caches
extends Node2D
## Les deux Égarés cachés, Marius Kairos (marius) et Le Muet (muet) : projectiles, supers au sol et ULTRA. Et le Marteau-piqueur de Mary.
## Marius, LE REMBOBINAGE : il arrête l'heure ; ses instants passés (des doubles d'or) frappent chacun un ennemi,
## puis le cadran repart à l'envers, les doubles rentrent dans son corps, et tous les coups tombent en même temps.
## Le Muet, LA FAÇADE : un carton, une rue de décor glisse derrière lui, trois façades basculent sur la scène ;
## il est debout, l'air de rien, exactement dans l'encadrement de la fenêtre.

const FILM := 40                 # le carton
const DROP := 84                 # les façades sont descendues
const FALL := 112                # elles basculent
const LAND := 134                # elles touchent terre
const FACADE := 184
const FW := 372.0                # largeur d'une façade debout
const FLAT := 0.29               # ce qu'il reste de sa hauteur, couchée au sol
const WIN := 0.585               # milieu de la fenêtre, depuis la base
const CLONE := 13                # une image de lui toutes les CLONE images
const HIT := 11
const REW := 46                  # le temps repart en arrière
const SNAP := 26
static var _tex := {}
static var _font: Font = null
static var _cv: CanvasLayer = null
static var _dial: Caches = null
static var _clones: Array = []
static var _house: Caches = null

var kind := ""                   # "pie", "beam", "gear", "rock", "splat", "dial", "clone", "house"
var gx := 0.0
var gy := 0.0
var gz := 0.0
var dir := 1
var t := 0
var life := 60
var travel := 0.0
var delay := 0
var vel := Vector2.ZERO
var rot := 0.0
var spin := 0.0
var size := 30.0
var a: Dictionary = {}           # planche du double
var fi := 0
var fi_end := 0
var k := 0.0
var seed_v := 0.0


static func img(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = G.load_texture("res://assets/fx/%s.png" % n)
	return _tex[n]


static func spawn(kd: String, x: float, y: float, d: int, lf: int, ground := false) -> Caches:
	var n := Caches.new()
	n.kind = kd
	n.gx = x
	n.gy = y
	n.dir = d
	n.life = lf
	n.seed_v = randf()
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	n.position = Vector2(roundf(x), roundf(y))
	(G.game.ground_fx if ground else G.game.world).add_child(n)
	return n


## Coup chargé : la tarte du Muet, le rayon du pendule de Marius
static func shot(p, m: Dictionary) -> void:
	var s: float = p.vis_scale
	if p.hero_id == "muet":
		pie(p, p.facing, m.travel * s, m.active + 2, p.body_h * 0.86)
		return
	var n := spawn("beam", p.gx + p.facing * 88.0 * s, p.gy + 1, p.facing, m.active + 8)
	n.gz = p.body_h * 0.84
	n.travel = m.travel * s - 60.0
	G.game._fx("flash", n.gx, p.gy, n.gz, 9).size = 26.0
	Audio.cue("gong", -4.0, 0.0)


static func pie(p, d: int, dist: float, lf: int, z: float) -> Caches:
	var n := spawn("pie", p.gx + d * 40.0 * p.vis_scale, p.gy + 1, d, lf)
	n.gz = z
	n.travel = dist
	return n


## Rochers et gravats du Marteau-piqueur
static func rubble(x: float, y: float, n: int, force: float, side: int) -> void:
	for i in n:
		var r := spawn("rock", x + randf_range(-9, 9), y + randf_range(-3, 5), side, randi_range(34, 52))
		r.vel = Vector2(side * randf_range(0.2, 2.2) + randf_range(-0.8, 0.8), randf_range(0.6, 1.0) * force)
		r.size = randf_range(5.0, 13.0)
		r.spin = randf_range(-0.3, 0.3)


## Supers au sol, appelés à chaque image à partir de la frappe
static func super_fx(p, m: Dictionary) -> void:
	var g = G.game
	var u: int = p.mframe - m.startup           # 1..active, puis récupération
	if u > m.active:
		return
	match p.hero_id:
		"meca":
			# la fissure court des deux côtés, un geyser de gravats à chaque coup de piston
			if u % 4 == 1:
				G.shake = maxf(G.shake, 3.5)
				Audio.cue("metal_hit" if u % 8 == 1 else "wood_hit", -7.0, 0.16)
				g.fx_dust(p.gx + randf_range(-16, 16), p.gy + 2)
			if u % 8 == 1:
				var j := mini(int(u / 8.0), 5)
				var dx: float = (26.0 + j * 19.0) * p.vis_scale
				for s in [-1, 1]:
					var cr: Fx = g._fx("crack", p.gx + s * dx, p.gy, 0, 70)
					cr.size = 26.0 + j * 2.0
					rubble(p.gx + s * dx, p.gy + 2, 9, 7.0 + j * 0.5, s)
					var sl := spawn("slab", p.gx + s * dx, p.gy + 1, s, 34)
					sl.size = 34.0 + j * 5.0
					var sm: Fx = g._fx("smoke", p.gx + s * dx, p.gy, 6, 30)
					sm.size = 17.0
					sm.vel = Vector2(s * 0.5, 0.9)
		"marius":
			if u == 1:
				Audio.cue("gong", 0.0, 0.0)
				p._gold_ring(p.gx, p.gy, 90.0, 0, 24)
			if u % 5 == 1 and u < m.active - 4:
				var j := int(u / 5.0)
				for s in [-1, 1]:
					var n := spawn("gear", p.gx + s * 16.0, p.gy + [3, -9, 9, -3][j % 4], s, 30)
					n.size = [54.0, 34.0, 44.0, 28.0][(j + (1 if s > 0 else 0)) % 4]
					# un sur deux roule au sol, l'autre file à hauteur de buste
					n.gz = n.size * 0.5 if j % 2 == 0 else p.body_h * randf_range(0.55, 0.9)
					n.travel = 215.0 * p.vis_scale
				Audio.cue("metal_hit", -9.0, 0.2)
			if u % 10 == 0:
				Audio.cue("tick", -2.0, 0.0)
			G.shake = maxf(G.shake, 1.5)
		"muet":
			# les tartes partent de sa main : image 2 (devant) et 7 (derrière) de chaque tour de 12
			var f: int = p.current_frame()[1] % 12
			if f != int(p.get_meta("tarte", -1)):
				p.set_meta("tarte", f)
				if f in [2, 7]:
					var d: int = p.facing if f == 2 else -p.facing
					pie(p, d, randf_range(130, 215) * p.vis_scale, 13, p.body_h * randf_range(0.72, 0.98))
					Audio.whiff(1)
	if u == m.active:
		p.hit_list = []
		p.attack_check(Moves.get_move("super_finish", p.hero_id))
		g.fx_wave(p.gx, p.gy)
		G.shake = maxf(G.shake, 9.0)
		match p.hero_id:
			"meca":
				Audio.cue("metal_hit", 2.0, 0.0)
				for s in [-1, 1]:
					for j in 3:
						rubble(p.gx + s * (40.0 + j * 42.0), p.gy + 2, 12, 9.5, s)
						var sl := spawn("slab", p.gx + s * (38.0 + j * 42.0), p.gy + 1, s, 40)
						sl.size = 52.0 + j * 12.0
						sl.delay = j * 3 + 1
					g.fx_sheet("hit_heavy", p.gx + s * 70.0, p.gy + 4, 120.0, s < 0)
			"marius":
				Audio.cue("gong", 2.0, 0.0)
				for j in 3:
					p._gold_ring(p.gx, p.gy, 90.0 + j * 55.0, j * 3, 24)
			"muet":
				Audio.cue("wood_break", 0.0, 0.0)
				for s in [-1, 1]:
					for j in 3:
						splat(p.gx + s * randf_range(60, 190), p.gy + 2, randf_range(24, 74), 1.3)


static func splat(x: float, y: float, z: float, s := 1.0) -> void:
	var n := spawn("splat", x, y, 1, 24)
	n.gz = z
	n.size = 15.0 * s


func _physics_process(_d: float) -> void:
	if delay > 0:
		delay -= 1
		visible = delay <= 0
		return
	t += 1
	match kind:
		"pie":
			rot = sin(t * 0.7) * 0.22
			var x := gx + dir * travel * t / float(life)
			var hit := t >= life
			for e in get_tree().get_nodes_in_group("enemies"):
				if t > 1 and not hit and is_instance_valid(e) and e.state != G.ST.DEAD and absf(e.gx - x) < 16.0 and absf(e.gy - gy) < 30.0:
					hit = true
			if hit:
				splat(x + dir * 8.0, gy + 3, gz - (8.0 * t / float(life)))
				queue_free()
				return
		"gear":
			rot += dir * (travel / life) / (size * 0.5)
			if int(t) % 4 == 0 and gz <= size * 0.5 + 1.0:
				var em: Fx = G.game._fx("ember", gx + dir * travel * t / float(life), gy, 3, 14)
				em.vel = Vector2(-dir * randf_range(0.5, 2.0), randf_range(0.8, 2.4))
				em.gold = true
		"rock":
			gx += vel.x
			gz += vel.y
			vel.y -= 0.42
			rot += spin
			if gz <= 0.0:
				gz = 0.0
				vel = Vector2(vel.x * 0.5, -vel.y * 0.3)
				spin *= 0.4
			position.x = roundf(gx)
		"dial":
			if G.game == null or G.game.ultra_t <= G.game.ULTRA_OUT:
				modulate = Color.WHITE
			if G.game == null or G.game.ultra_t <= 0:
				k = maxf(0.0, k - 0.08)
				if k <= 0.0:
					queue_free()
		"clone", "house":
			if G.game == null or G.game.ultra_t <= 0:
				queue_free()
	if t > life:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var u := clampf(t / float(maxi(1, life)), 0.0, 1.0)
	match kind:
		"pie":
			var tx := img("tarte")
			var s: Vector2 = tx.get_size() * (32.0 / tx.get_width())
			var p := Vector2(dir * travel * u, -gz + 8.0 * u * u)
			for i in 3:                                  # deux traits de vitesse blancs
				draw_line(p + Vector2(-dir * 14.0, -5.0 + i * 5.0), p + Vector2(-dir * [42.0, 56.0, 36.0][i], -5.0 + i * 5.0), Color(1, 1, 1, 0.75), 1.6)
			draw_set_transform(p, rot, Vector2(dir, 1))
			draw_texture_rect(tx, Rect2(-s * 0.5, s), false)
			draw_set_transform(Vector2.ZERO)
		"splat":
			# éclaboussure de crème : une étoile de gouttes qui s'écarte, puis coule
			var o := 1.0
			var g := ease(minf(1.0, u * 4.0), 0.4) * (1.0 - pow(maxf(0.0, u - 0.5) * 2.0, 2.0))
			for pass_i in 2:
				var c := Color(0.62, 0.62, 0.66, o) if pass_i == 0 else Color(1, 1, 1, o)
				var gr := 1.4 if pass_i == 0 else 0.0
				draw_circle(Vector2(0, -gz + 5.0 * u), size * 0.62 * g + gr, c)
				for i in 9:
					var an := i * TAU / 9.0 + seed_v * 6.0
					var l := size * (0.6 + 0.55 * fmod(seed_v * 7.3 + i * 0.37, 1.0)) * g
					var q := Vector2(cos(an) * l, sin(an) * l * 0.85 - gz + 26.0 * u * u)
					draw_circle(q, g * size * (0.22 + 0.16 * fmod(i * 0.61 + seed_v, 1.0)) + gr, c)
		"beam":
			var g := ease(minf(1.0, t / 5.0), 0.5)
			var o := 1.0 - maxf(0.0, u - 0.6) / 0.4
			var l := travel * g
			for w in [[15.0, Color(1.0, 0.72, 0.2, 0.3 * o)], [9.0, Color(1.0, 0.82, 0.35, 0.75 * o)], [4.0, Color(1, 1, 0.94, o)]]:
				var h: float = w[0] * (0.35 + 0.65 * o)
				draw_colored_polygon(PackedVector2Array([Vector2(0, -gz - h * 0.4), Vector2(dir * l, -gz - h), Vector2(dir * (l + h), -gz), Vector2(dir * l, -gz + h), Vector2(0, -gz + h * 0.4)]), w[1])
			for i in 5:                                  # des heures défilent dans le rayon
				var x := dir * fmod(i * 0.2 + u * 0.7, 1.0) * l
				draw_arc(Vector2(x, -gz), 11.0, 0, TAU, 18, Color(0.35, 1.0, 0.9, 0.9 * o), 1.6)
				draw_line(Vector2(x, -gz), Vector2(x, -gz) + Vector2.from_angle(-t * 0.5 + i) * 8.0, Color(1, 1, 1, o), 1.5)
			draw_circle(Vector2(0, -gz), 13.0 * o, Color(0.45, 1.0, 0.92, 0.55 * o))
			draw_circle(Vector2(0, -gz), 7.0 * o, Color(1, 1, 1, o))
		"gear":
			var p := Vector2(dir * travel * ease(u, 0.8), -gz)
			var o := 1.0 - maxf(0.0, u - 0.8) / 0.2
			for i in 3:                                  # traînée lumineuse
				_gear(p - Vector2(dir * (3 - i) * 11.0, 0), size, rot, Color(1.0, 0.85, 0.4, [0.12, 0.22, 0.36][i] * o))
			_gear(p, size, rot, Color(1, 1, 1, o))
		"rock":
			var o := clampf((life - t) / 10.0, 0.0, 1.0)
			var pts := PackedVector2Array()
			for i in 6:
				var an := i * TAU / 6.0 + rot
				pts.append(Vector2.from_angle(an) * size * (0.38 + 0.2 * fmod(seed_v * 5.0 + i * 0.43, 1.0)) + Vector2(0, -gz - size * 0.3))
			draw_colored_polygon(pts, Color(0.38, 0.33, 0.37, o).lightened(0.25 * seed_v))
			draw_line(pts[3], pts[4], Color(0.86, 0.82, 0.76, o), 1.3)
			draw_line(pts[4], pts[5], Color(0.86, 0.82, 0.76, o), 1.3)
		"slab":
			# trois éclats de bitume dressés par le choc, éclairés par en dessous, qui se renfoncent
			var up := ease(minf(1.0, t / 4.0), 0.3) * (1.0 - pow(maxf(0.0, u - 0.6) / 0.4, 2.0))
			draw_circle(Vector2(0, -3), size * 0.42 * up, Color(1.0, 0.55, 0.15, 0.4 * (1.0 - u)))
			for i in 3:
				var bx: float = [-0.34, 0.36, 0.0][i] * size
				var hh: float = [0.66, 0.78, 1.0][i] * size * up * (0.85 + 0.3 * fmod(seed_v * 3.1 + i * 0.41, 1.0))
				var lean: float = dir * size * [0.1, 0.34, 0.24][i]
				var w := size * 0.2
				var top := Vector2(bx + lean, -hh)
				if hh < 2.0:
					continue
				draw_colored_polygon(PackedVector2Array([Vector2(bx - w, 2), top + Vector2(-w * 0.35, hh * 0.12), top, Vector2(bx + w * 0.15, 3)]), Color(0.36, 0.3, 0.36))
				draw_colored_polygon(PackedVector2Array([Vector2(bx + w * 0.15, 3), top, top + Vector2(w * 0.5, hh * 0.24), Vector2(bx + w, 1)]), Color(0.17, 0.13, 0.19))
				draw_line(Vector2(bx + w * 0.15, 3), top, Color(1.0, 0.68, 0.36), 1.4)
				draw_line(top.lerp(Vector2(bx - w, 2), 0.35), top.lerp(Vector2(bx, 3), 0.6), Color(0.12, 0.09, 0.14), 1.0)      # une fissure
		"dial":
			_draw_dial()
		"clone":
			_draw_clone()
		"house":
			_draw_street()


func _gear(p: Vector2, s: float, r: float, c: Color) -> void:
	draw_set_transform(p, r)
	draw_texture_rect(img("engrenage"), Rect2(-s * 0.5, -s * 0.5, s, s), false, c)
	draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------ ULTRA
static func _n() -> int:
	return clampi(G.game.ultra_targets.size(), 5, 8)


static func body(id: String) -> int:
	return FACADE if id == "muet" else 16 + _n() * CLONE + REW + SNAP


static func ultra(g: Node2D, p: Node2D, b: int) -> void:
	if p.hero_id == "muet":
		_facade(g, p, b)
	else:
		_rembobinage(g, p, b)


## calque plein écran, sous l'interface : 0 = film muet (noir et blanc, grain, iris), 1 = le temps arrêté
static func _screen(mode: int) -> void:
	if is_instance_valid(_cv):
		_cv.queue_free()
	_cv = CanvasLayer.new()
	_cv.layer = 0
	var r := ColorRect.new()
	r.size = Vector2(G.GAME_W, 360)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_nearest;
uniform float k = 0.0;
uniform float mode = 0.0;
uniform float card = 0.0;
uniform float tt = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	if (mode > 0.5) {
		// bande qui se rembobine : lignes décalées pendant le retour en arrière
		float b = step(0.82, h(vec2(floor(uv.y * 46.0), floor(tt * 20.0)))) * card;
		uv.x += b * 0.025 * sin(tt * 40.0 + uv.y * 30.0);
	}
	vec3 c = textureLod(scr, uv, 0.0).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	if (mode < 0.5) {
		float f = 0.94 + 0.06 * h(vec2(floor(tt * 14.0), 1.0));
		vec3 g = vec3(clamp((l - 0.06) * 1.35, 0.0, 1.0)) * f;
		g += (h(floor(uv * vec2(640.0, 360.0)) + floor(tt * 18.0)) - 0.5) * 0.1;
		float sx = h(vec2(floor(tt * 9.0), 7.0));
		g += 0.22 * smoothstep(0.0016, 0.0, abs(uv.x - sx));
		vec2 q = (uv - 0.5) * vec2(1.0, 0.86);
		g *= 1.0 - smoothstep(0.42, 0.62, length(q));
		c = mix(c, g, k);
	} else {
		float gold = clamp((min(c.r, c.g) - c.b) * 3.0, 0.0, 1.0) * smoothstep(0.55, 0.72, c.g / max(c.r, 0.01));
		vec3 g = mix(vec3(l) * vec3(0.72, 0.98, 1.02), c, max(gold, 0.18));
		g += 0.05 * card * sin(uv.y * 900.0);
		c = mix(c, g, k);
	}
	COLOR = vec4(c, 1.0);
}"""
	var mt := ShaderMaterial.new()
	mt.shader = sh
	mt.set_shader_parameter("mode", float(mode))
	r.material = mt
	_cv.add_child(r)
	if mode == 0:
		var card := Node2D.new()
		card.name = "carton"
		card.draw.connect(_draw_card.bind(card))
		_cv.add_child(card)
	G.game.add_child(_cv)


static func _sv(n: String, v: float) -> void:
	if is_instance_valid(_cv):
		(_cv.get_child(0) as ColorRect).material.set_shader_parameter(n, v)
		(_cv.get_child(0) as ColorRect).material.set_shader_parameter("tt", fmod(Engine.get_physics_frames() / 60.0, 60.0))


static var _gold_mat: ShaderMaterial = null


## les doubles sont coulés dans l'or : la planche n'y garde que ses lumières
static func _gold() -> ShaderMaterial:
	if _gold_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = clamp(dot(c.rgb, vec3(0.35, 0.45, 0.2)) * 2.1, 0.0, 1.0);
	COLOR = vec4(mix(vec3(0.36, 0.17, 0.02), vec3(1.0, 0.95, 0.62), l), c.a) * tint;
}"""
		_gold_mat = ShaderMaterial.new()
		_gold_mat.shader = sh
	return _gold_mat


## carton d'intertitre du film muet
static func _draw_card(c: Node2D) -> void:
	var o: float = c.get_meta("a", 0.0)
	if o <= 0.0:
		return
	c.draw_rect(Rect2(0, 0, G.GAME_W, 360), Color(0.03, 0.03, 0.03, o))
	var w := Color(0.92, 0.92, 0.9, o)
	c.draw_rect(Rect2(96, 88, 448, 184), w, false, 3.0)
	c.draw_rect(Rect2(104, 96, 432, 168), w, false, 1.0)
	for q in [Vector2(104, 96), Vector2(536, 96), Vector2(104, 264), Vector2(536, 264)]:
		c.draw_circle(q, 7.0, Color(0.03, 0.03, 0.03, o))
		c.draw_arc(q, 7.0, 0, TAU, 20, w, 1.5)
	if _font == null:
		var fv := FontVariation.new()         # penchée, comme un intertitre
		fv.base_font = Txt.body()
		fv.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
		_font = fv
	var f := _font
	Txt.draw(c, f, Vector2(104, 174), "« Attention au décor ! »", HORIZONTAL_ALIGNMENT_CENTER, 432, 26, w)
	Txt.draw(c, f, Vector2(104, 212), "Personne ne l'entendit.", HORIZONTAL_ALIGNMENT_CENTER, 432, 14, Color(w, 0.8 * o))


static func close() -> void:
	if is_instance_valid(_cv):
		_cv.queue_free()
	_cv = null


# ---------------- Marius
static func _rembobinage(g: Node2D, p: Node2D, b: int) -> void:
	var ts: Array = g._ultra_live()
	var n := _n()
	if b <= 1:
		_screen(1)
		_clones = []
		_dial = spawn("dial", g.cam_x + G.GAME_W * 0.5, G.band(p.gx, p.gy).x + 1.0, 1, 100000, true)
		_dial.modulate = Color(2.3, 2.6, 1.9)                # le sol est assombri pendant l'ULTRA, pas le cadran
		Audio.cue("gong", 4.0, 0.0)
		G.super_flash = 6
	if not is_instance_valid(_dial):
		return
	_sv("k", clampf(b / 14.0, 0.0, 1.0))
	_dial.k = clampf(b / 16.0, 0.0, 1.0)
	var c := b - 16
	if c < 0:
		g._ua(p, "taunt", 0.2 + 0.25 * b / 16.0)             # il lève sa montre : l'heure s'arrête
		return
	if c < n * CLONE:
		# 1. ses instants : un double d'or apparaît contre chaque ennemi et reste figé sur son coup
		g._ua(p, "taunt", 0.45)
		var i := c / CLONE
		_dial.rot = lerpf(_dial.rot, i * TAU / 8.0, 0.3)
		if c % CLONE == 0:
			var e = ts[i % ts.size()] if ts.size() > 0 else null
			var s := -1 if i % 2 == 0 else 1
			var mv: Array = [["atk1", 0, 5, 62.0], ["launcher", 3, 8, 40.0], ["atk3", 0, 5, 44.0], ["finisher", 7, 12, 56.0]][i % 4]
			var x: float = e.gx if e != null else g.cam_x + 90.0 + fmod(i * 197.0, G.GAME_W - 180.0)
			var q := spawn("clone", x + s * mv[3], (e.gy if e != null else p.gy + (i % 3 - 1) * 12.0) + 1, -s, 100000)
			q.a = p.anims[mv[0]]
			q.fi = mv[1]
			q.fi_end = mv[2]
			q.size = p.vis_scale * float(q.a.get("scale", 1.0))
			q.material = _gold()
			q.set_meta("e", e)
			_clones.append(q)
			Audio.cue("tick", 3.0, 0.0)
		elif c % CLONE == 6:
			var q: Caches = _clones[-1]
			var e = q.get_meta("e") if q.has_meta("e") else null      # plus personne debout : pas de cible
			if is_instance_valid(e):
				g._ultra_mark(e)
			g.fx_sheet("hit_heavy", q.gx + q.dir * 46.0, q.gy + 3, 90.0, q.dir < 0)
			Audio.whiff(2)
		return
	c -= n * CLONE
	if c < REW:
		# 2. le film repart en arrière : le cadran s'emballe, les doubles rentrent dans son corps
		var u := c / float(REW)
		_sv("card", 1.0)
		if c == 0:
			Audio.cue("wind", 2.0, 0.0)
		if c % maxi(2, 8 - c / 7) == 0:
			Audio.cue("tick", 1.0, 0.0)
		_dial.rot -= 0.05 + 0.5 * u
		g._ua(p, "super_charge", 0.2 + 0.7 * u)
		G.shake = maxf(G.shake, 1.0 + 4.0 * u)
		for i in _clones.size():
			var q = _clones[i]
			if not is_instance_valid(q):
				continue
			if not q.has_meta("x0"):
				q.set_meta("x0", Vector2(q.gx, q.gy))
			var w := clampf((u * 1.25 - i * 0.04) / 0.95, 0.0, 1.0)
			var at: Vector2 = Vector2(q.get_meta("x0")).lerp(Vector2(p.gx, p.gy - 1), w * w)
			q.gx = at.x
			q.gy = at.y
			q.k = w
			q.position = at.round()
			if w >= 1.0:
				p._gold_ring(p.gx, p.gy, 44.0, 0, 12)
				q.queue_free()
		return
	c -= REW
	# 3. il écarte les bras, l'heure repart : tous les coups tombent d'un seul bloc
	_sv("card", 0.0)
	g._ua(p, "super_spin", c / 2, true)
	if c == 0:
		G.super_flash = 12
		G.shake = 12.0
		Audio.cue("gong", 5.0, 0.0)
		for j in 4:
			p._gold_ring(p.gx, p.gy, 70.0 + j * 70.0, j * 3, 26)
	if c % 4 == 0:
		for s in [-1, 1]:
			var q := spawn("gear", p.gx + s * 10.0, p.gy + randf_range(-8, 10), s, 34)
			q.size = randf_range(36, 84)
			q.gz = q.size * 0.5 + (0.0 if c % 8 == 0 else randf_range(20, 60))
			q.travel = 380.0
	_sv("k", clampf((SNAP - c) / 12.0, 0.0, 1.0))
	if c % 6 == 3:
		for e in ts:
			g.fx_sheet("hit_heavy", e.gx, e.gy + 2, 100.0, e.gx < p.gx)
		G.shake = maxf(G.shake, 9.0)


func _draw_dial() -> void:
	# grand cadran couché sur la rue, l'engrenage tourne au milieu ; les aiguilles suivent "rot"
	var c := Vector2(0, 34)
	var R := 300.0 * ease(k, 0.5)
	var sq := 0.27
	draw_set_transform(c, 0.0, Vector2(1, sq))
	draw_circle(Vector2.ZERO, R, Color(0.05, 0.2, 0.24, 0.5 * k))
	for w in [[7.0, Color(1.0, 0.72, 0.22, 0.45 * k)], [2.6, Color(1.0, 0.93, 0.66, k)]]:
		draw_arc(Vector2.ZERO, R, 0, TAU, 90, w[1], w[0], true)
		draw_arc(Vector2.ZERO, R * 0.8, 0, TAU, 80, w[1], w[0] * 0.6, true)
	for i in 60:
		var d := Vector2.from_angle(i * TAU / 60.0)
		draw_line(d * R * (0.8 if i % 5 == 0 else 0.92), d * R, Color(1.0, 0.93, 0.66, k), 5.0 if i % 5 == 0 else 1.5)
	for q in [[rot, 0.74, 12.0], [rot / 12.0 - 1.2, 0.48, 17.0]]:
		var d := Vector2.from_angle(q[0] - PI * 0.5)
		var nn := d.orthogonal()
		draw_colored_polygon(PackedVector2Array([-d * 26.0, nn * q[2] * 0.7, d * R * q[1], -nn * q[2] * 0.7]), Color(0.45, 1.0, 0.92, 0.95 * k))
	draw_set_transform_matrix(Transform2D(0.0, Vector2(1, sq), 0.0, c) * Transform2D(rot * 0.7, Vector2.ZERO))
	var s := R * 0.62
	draw_texture_rect(img("engrenage"), Rect2(-s * 0.5, -s * 0.5, s, s), false, Color(1, 1, 1, 0.9 * k))
	draw_set_transform(Vector2.ZERO)


func _draw_clone() -> void:
	var f := clampi(int(lerpf(fi, fi_end, minf(1.0, t / 7.0))), 0, int(a.frames) - 1)
	if k > 0.0:
		f = clampi(int(lerpf(fi_end, fi, k)), 0, int(a.frames) - 1)      # il rejoue son geste à l'envers
	var o := minf(1.0, t / 4.0) * (1.0 - 0.45 * k)
	for q in [[3.0, Color(1.0, 0.75, 0.2, 0.45 * o)], [-3.0, Color(1.0, 0.75, 0.2, 0.45 * o)], [0.0, Color(1.0, 0.93, 0.62, 0.92 * o)]]:
		draw_set_transform(Vector2(q[0], 0), 0.0, Vector2(dir * size, size))
		frame_on(self, a, f, q[1])
	draw_set_transform(Vector2.ZERO)


static func frame_on(cv: CanvasItem, an: Dictionary, i: int, tint: Color) -> void:
	var r := float(an.get("res", 1))
	if an.has("t"):
		var q: Array = an.t
		var j := i * 6
		cv.draw_texture_rect_region(an.tex, Rect2(-float(an.origin[0]) + q[j + 4] / r, -float(an.origin[1]) + q[j + 5] / r, q[j + 2] / r, q[j + 3] / r), Rect2(q[j], q[j + 1], q[j + 2], q[j + 3]), tint)
	else:
		var cl := int(an.get("cols", 100000))
		cv.draw_texture_rect_region(an.tex, Rect2(-an.origin[0], -an.origin[1], an.w, an.h), Rect2(int(i % cl) * an.w * r, int(i / cl) * an.h * r, an.w * r, an.h * r), tint)


# ---------------- Le Muet
static func _facade(g: Node2D, p: Node2D, b: int) -> void:
	var ts: Array = g._ultra_live()
	if b <= 1:
		_screen(0)
		Audio.cue("tick", 2.0, 0.0)
	var card: Node2D = _cv.get_node("carton") if is_instance_valid(_cv) else null
	if card != null:
		card.set_meta("a", clampf(minf((b - 1) / 4.0, (FILM - b) / 5.0), 0.0, 1.0))
		card.position = Vector2(randf_range(-0.7, 0.7), randf_range(-0.7, 0.7))
		card.queue_redraw()
	_sv("k", clampf(minf(b / 4.0, (FACADE - b) / 14.0), 0.0, 1.0))
	if b == FILM / 2:                                     # derrière le carton, on règle la scène
		p.gx = clampf(p.gx, g.cam_x + 190.0, g.cam_x + G.GAME_W - 190.0)
		var bd := G.band(p.gx, p.gy)
		p.gy = clampf(p.gy, minf(bd.x + 56.0, bd.y), bd.y)       # la façade se dresse au bord de la rue, pas dans le mur
		p.sync_node()
		var hh: float = FW * img("facade").get_height() / img("facade").get_width()
		_house = spawn("house", p.gx, p.gy - hh * FLAT * WIN, 1, 100000)
		_house.size = hh
	if b < FILM:
		g._ua(p, "idle", b / 5, true)
		return
	if not is_instance_valid(_house):
		return
	_house.t = b
	if b in [FILM + 16, FILM + 23, FILM + 30]:            # chaque décor touche le sol
		G.shake = 5.0
		Audio.cue("wood_hit", 0.0, 0.1)
	if b < DROP:
		g._ua(p, "idle", b / 5, true)
	elif b < LAND:
		g._ua(p, "taunt", 0.9 * (b - DROP) / 80.0)        # il salue du seau, sans rien voir
		if b in [DROP + 4, DROP + 16]:
			Audio.cue("wood_hit", -6.0, 0.3)
		if b == FALL:
			Audio.cue("fall", 2.0, 0.0)
	elif b == LAND:
		p.z_index = 60
		G.shake = 20.0
		G.super_flash = 6
		Audio.cue("wood_break", 6.0, 0.0)
		Audio.cue("metal_hit", 0.0, 0.0)
		for e in ts:
			g._ultra_mark(e)
		for i in 26:
			var sm: Fx = g._fx("smoke", g.cam_x + i * 26.0, p.gy + 60.0 + randf_range(-14, 10), randf_range(0, 8), randi_range(40, 60))
			sm.size = randf_range(18, 34)
			sm.vel = Vector2(randf_range(-0.8, 0.8), randf_range(0.2, 0.9))
			sm.z_index = 62
		splinters(g, p, 22)
	else:
		p.z_index = 60
		# debout dans l'encadrement ; il regarde à gauche, à droite, soulève son seau
		var c := b - LAND
		g._ua(p, "taunt", 0.45 + 0.5 * minf(1.0, c / 40.0))
		if c == 40:
			splinters(g, p, 40)
			G.shake = 12.0
			Audio.cue("wood_break", 3.0, 0.1)


static func splinters(g: Node2D, p: Node2D, n: int) -> void:
	for i in n:
		var r := spawn("rock", g.cam_x + randf() * G.GAME_W, p.gy + randf_range(-40, 50), 1 if randf() < 0.5 else -1, randi_range(36, 60))
		r.vel = Vector2(randf_range(-2.4, 2.4), randf_range(4.0, 9.0))
		r.size = randf_range(6, 14)
		r.spin = randf_range(-0.4, 0.4)
		r.z_index = 61


func _draw_street() -> void:
	# les deux maisons des côtés d'abord, celle du milieu par-dessus
	for i in [-1, 1, 0]:
		var b: float = t - [7, 0, 14][i + 1]
		var drop := clampf((b - FILM) / 16.0, 0.0, 1.0)
		var y := -(1.0 - drop * drop) * 520.0
		if drop >= 1.0:
			y = -absf(sin(minf(PI, (b - FILM - 16.0) * 0.45))) * 7.0 * exp(-(b - FILM - 16.0) * 0.1)
		var tw: float = t - [3, 0, 5][(i + 1) % 3]              # elles basculent presque ensemble
		var an := 0.0
		if tw > DROP and tw <= FALL:
			an = 0.035 * sin((tw - DROP) * 0.42) * (tw - DROP) / float(FALL - DROP)
		elif tw > FALL:
			an = PI * 0.5 * pow(clampf((tw - FALL) / float(LAND - FALL - 5), 0.0, 1.0), 2.4)
		var fade := clampf((FACADE - 10 - t) / 8.0, 0.0, 1.0)
		_panel(Vector2(i * (FW - 6.0), y), an, i != 0, Color(1, 1, 1, fade) if i == 0 else Color(0.86, 0.86, 0.86, fade))
	z_index = 58 if t > FALL + 9 else 0


## une façade inclinée de "an" vers nous (0 debout, 90° couchée), dessinée en bandes : le haut grossit en approchant
func _panel(o: Vector2, an: float, flip: bool, c: Color) -> void:
	var tx := img("facade")
	var n := 22
	var pl := Vector2.ZERO
	var pr := Vector2.ZERO
	var pv := 1.0
	for i in n + 1:
		var u := float(i) / n
		var h := u * size
		var z := h * sin(an)                              # ce qui vient vers nous
		var g := 1.0 + 0.5 * (z / size) * cos(an) + 0.1 * z / size
		var y := o.y - h * cos(an) * g + z * FLAT
		var w := FW * 0.5 * g
		var l := Vector2(o.x * g - w, y)
		var r := Vector2(o.x * g + w, y)
		var v := 1.0 - u
		if i > 0 and absf(y - pl.y) > 0.05:
			var u0 := 1.0 if flip else 0.0
			draw_polygon(PackedVector2Array([l, r, pr, pl]), PackedColorArray([c]), PackedVector2Array([Vector2(u0, v), Vector2(1.0 - u0, v), Vector2(1.0 - u0, pv), Vector2(u0, pv)]), tx)
		pl = l
		pr = r
		pv = v
