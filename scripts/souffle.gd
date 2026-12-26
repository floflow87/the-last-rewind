class_name Souffle
extends Node2D
## LES FONDS RESPIRENT (tous les mondes sauf Le Cœur, qui a `Vie`) : les images peintes bougent sur place, sans rien redessiner.
## Ciel : les nuages glissent (lune et soleil fixes), le rideau d'énergie ruisselle, la mer du port miroite.
## Villes lointaines : des fenêtres s'éteignent et se rallument. Rue : lampes, tubes, feuillages, tentures, reflets du sol.
## Et par monde : phares, cheminées, métro aérien, projecteurs, oiseaux, pétales, porte du coffre qui tourne.

const NOISE := """
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
"""
const SKY := """shader_type canvas_item;
uniform vec3 moon;            // centre et rayon (pixels) de l'astre, qui ne bouge pas
uniform float sea = 99999.0;  // la mer commence ici
uniform float amp = 1.0;
""" + NOISE + """
float veil(vec3 c) { return smoothstep(0.22, 0.55, min(c.g, c.b) - c.r); }
void fragment() {
	vec2 ps = TEXTURE_PIXEL_SIZE;
	vec2 px = UV / ps;
	vec4 c = texture(TEXTURE, UV);
	// deux copies glissent en se relayant : les nuages avancent sans jamais revenir
	float p = fract(TIME * 0.055);
	float q = fract(p + 0.5);
	float far = 0.45 + 0.55 * smoothstep(0.0, 560.0, px.y);
	vec2 w = vec2(0.0, 2.0 * sin(px.x * 0.011 + TIME * 0.35));
	vec3 a = texture(TEXTURE, clamp(UV - (vec2((p - 0.5) * 46.0 * far, 0.0) + w) * ps, ps, 1.0 - ps)).rgb;
	vec3 b = texture(TEXTURE, clamp(UV - (vec2((q - 0.5) * 46.0 * far, 0.0) + w) * ps, ps, 1.0 - ps)).rgb;
	float k = abs(p * 2.0 - 1.0);
	float still = smoothstep(moon.z, moon.z * 1.7, distance(px, moon.xy)) * (1.0 - smoothstep(sea - 20.0, sea, px.y));
	float m = veil(c.rgb);
	still *= (1.0 - smoothstep(0.0, 0.3, m)) * (1.0 - step(0.02, max(veil(a), veil(b)))) * amp;
	c.rgb = mix(c.rgb, mix(a, b, k), still);
	// l'astre luit
	c.rgb *= 1.0 + 0.07 * sin(TIME * 0.8) * (1.0 - smoothstep(moon.z, moon.z * 3.0, distance(px, moon.xy)));
	// la houle : chaque ligne glisse à son rythme, les crêtes scintillent
	if (px.y > sea) {
		float d = (px.y - sea) / 100.0;
		vec3 s = texture(TEXTURE, clamp(UV + vec2(sin(px.y * 0.21 - TIME * 1.6) * (2.0 + 5.0 * d) + sin(TIME * 0.5) * 6.0, sin(px.x * 0.02 + TIME * 1.3) * 2.0 * d) * ps, ps, 1.0 - ps)).rgb;
		c.rgb = s * (1.0 + 0.8 * smoothstep(0.25, 0.6, max(s.g, s.r)) * sin(TIME * 3.0 + hash(floor(px / vec2(9.0, 4.0))) * 6.28));
	}
	// le rideau d'énergie peint ruisselle
	vec2 v = px * 0.5;
	float col = fract(sin(floor(v.x / 9.0) * 12.9898) * 43758.5453);
	float run = pow(0.5 + 0.5 * sin(v.y * 0.05 - TIME * (2.0 + 2.5 * col) + col * 40.0), 6.0);
	float wave = pow(0.5 + 0.5 * sin(v.x * 0.012 - TIME * 0.9), 10.0);
	m *= VEIL_ON;
	c.rgb *= 1.0 + m * (0.55 * run + 0.6 * wave - 0.14);
	c.rgb += vec3(0.05, 0.14, 0.13) * m * (run + wave);
	COLOR = c;
}"""
const FAR := """shader_type canvas_item;
uniform float water = 99999.0;
uniform float neon = 0.0;
uniform float sway = 0.0;
""" + NOISE + """
bool leaf(vec3 c) { return c.g > c.r * 1.04 && c.g > c.b * 1.35 && c.g > 0.07; }
void fragment() {
	vec2 ps = TEXTURE_PIXEL_SIZE;
	vec2 px = UV / ps;
	vec2 uv = UV;
	if (px.y > water) uv.x += (sin(px.y * 0.35 - TIME * 2.2) * 3.5 + sin(px.y * 0.13 + TIME * 1.1) * 2.5) * ps.x;
	vec4 c = texture(TEXTURE, uv);
	if (sway > 0.0 && leaf(c.rgb)) {
		vec4 q = texture(TEXTURE, UV + vec2(sin(px.x * 0.03 + px.y * 0.05 + TIME * 1.6) * sway * ps.x, 0.0));
		if (leaf(q.rgb)) c.rgb = q.rgb;
	}
	// fenêtres : un appartement sur cinq s'éteint, puis se rallume
	float lit = smoothstep(0.42, 0.68, c.r) * smoothstep(0.10, 0.30, c.r - c.b) * smoothstep(0.62, 0.82, c.g / max(c.r, 0.01));
	vec2 cell = floor(px / vec2(46.0, 34.0));
	float s = hash(cell);
	float off = smoothstep(0.55, 0.60, sin(TIME * (0.10 + 0.22 * hash(cell + 7.0)) + s * 40.0));
	c.rgb *= 1.0 - lit * step(0.45, s) * off * 0.78;
	c.rgb *= 1.0 + lit * 0.10 * sin(TIME * (3.0 + 5.0 * s) + s * 60.0);
	// néons et rideau turquoise
	float n = max(smoothstep(0.18, 0.5, min(c.g, c.b) - c.r), smoothstep(0.2, 0.55, min(c.r, c.b) - c.g)) * neon;
	c.rgb *= 1.0 + n * (0.22 * sin(TIME * (1.2 + 1.6 * hash(floor(px / vec2(120.0, 900.0)))) + px.y * 0.02) + 0.45 * pow(0.5 + 0.5 * sin(px.y * 0.03 + px.x * 0.004 + TIME * 2.4), 12.0));
	COLOR = c;
}"""
const STREET := """shader_type canvas_item;
uniform float res;
uniform vec2 org;
uniform float cloth = 0.0;
uniform float sway = 0.0;
uniform float tubes = 0.0;
uniform float acid = 0.0;
uniform float lamps = 1.0;
uniform vec3 wet = vec3(0.0, -1.0, 99999.0);     // de x à x, sous y : le sol mouillé miroite
varying vec2 wp;
""" + NOISE + """
bool leaf(vec3 c) { return c.g > c.r * 1.06 && c.g > c.b * 1.30 && c.g > 0.08 && c.g < 0.66; }
bool red(vec3 c) { return c.r > 0.16 && c.r > c.g * 2.3 && c.r > c.b * 1.9; }
void vertex() { wp = VERTEX / res + org; }
void fragment() {
	vec2 ps = TEXTURE_PIXEL_SIZE * res;
	vec4 c = texture(TEXTURE, UV);
	if (sway > 0.0 && leaf(c.rgb)) {
		float g = 0.65 + 0.35 * sin(TIME * 0.45 + wp.x * 0.004);          // rafales
		vec4 q = texture(TEXTURE, UV + vec2(sin(wp.x * 0.05 + wp.y * 0.07 + TIME * 2.0) * sway * g, sin(wp.x * 0.09 - TIME * 1.5) * sway * 0.4 * g) * ps);
		if (leaf(q.rgb) && q.a > 0.5) c.rgb = q.rgb;
	}
	if (cloth > 0.0 && red(c.rgb)) {
		vec4 q = texture(TEXTURE, UV + vec2(sin(wp.y * 0.09 - TIME * 2.3 + wp.x * 0.03) * cloth * ps.x, 0.0));
		if (red(q.rgb)) c.rgb = q.rgb;
		c.rgb *= 1.0 + 0.13 * sin(wp.x * 0.10 + wp.y * 0.05 - TIME * 2.3);
	}
	if (wp.x > wet.x && wp.x < wet.y && wp.y > wet.z) {
		vec3 q = texture(TEXTURE, UV + vec2(sin(wp.y * 0.55 - TIME * 2.4) * 1.3 + sin(wp.y * 0.21 + TIME * 1.3) * 1.0, 0.0) * ps).rgb;
		float k = smoothstep(0.24, 0.5, max(max(c.r, c.g), max(q.r, q.g)));
		c.rgb = mix(c.rgb, q, k) * (1.0 + 0.16 * k * sin(TIME * 2.6 + wp.x * 0.05 + wp.y * 0.12));
	}
	// lampes et flammes : chacune tremble à son rythme
	float s = hash(floor(wp / 64.0));
	float f = smoothstep(0.80, 0.97, c.r) * smoothstep(0.22, 0.48, c.r - c.b) * lamps;
	c.rgb *= 1.0 + f * (0.11 * sin(TIME * (4.0 + 5.0 * s) + s * 40.0) + 0.07 * sin(TIME * 17.0 + s * 90.0));
	// cristaux, écrans, énergie turquoise
	float m = smoothstep(0.16, 0.42, min(c.g, c.b) - c.r);
	float run = pow(0.5 + 0.5 * sin(wp.x * 0.045 + wp.y * 0.035 - TIME * 3.4), 6.0);
	c.rgb *= 1.0 + m * (0.55 * run - 0.10);
	// vert acide de Kairos : la lumière court dans les rampes
	float g = smoothstep(0.18, 0.45, c.g - max(c.r, c.b)) * acid;
	c.rgb *= 1.0 + g * (0.55 * pow(0.5 + 0.5 * sin(wp.x * 0.022 - TIME * 2.6), 8.0) + 0.45 * pow(0.5 + 0.5 * sin(wp.y * 0.05 + TIME * 2.0 + s * 9.0), 8.0) - 0.10);
	// tubes fluorescents fatigués : un sur trois hoquette
	float tu = smoothstep(0.62, 0.85, c.g) * smoothstep(-0.02, 0.08, c.g - c.r) * tubes;
	float id = hash(vec2(floor(wp.x / 150.0), 3.0));
	float gl = step(0.62, id) * step(0.55, sin(TIME * 0.9 + id * 50.0)) * step(0.35, hash(vec2(floor(TIME * 14.0), id)));
	c.rgb *= 1.0 - tu * (0.5 * gl + 0.05 * sin(TIME * 40.0));
	COLOR = c;
}"""
const WHEEL := """shader_type canvas_item;
uniform vec2 c;
uniform float r;
uniform float r2;
void fragment() {
	vec2 q = UV / TEXTURE_PIXEL_SIZE - c;
	float d = length(q);
	float t = TIME * 0.35;
	float n = floor(t);
	float a = -(n + smoothstep(0.0, 0.55, fract(t))) * 0.5236;      // un cran de serrure à la fois
	if (d < r2) a = TIME * 0.9;
	vec4 k = texture(TEXTURE, (c + mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q) * TEXTURE_PIXEL_SIZE);
	COLOR = vec4(k.rgb, (1.0 - smoothstep(r - 2.0, r, d)) * step(-196.0, q.x));
}"""

# ciel : [astre x, y, rayon (pixels), début de la mer, force]
const SKIES := {"ferrailles": [449, 218, 64, 99999, 0.8], "neon": [479, 309, 56, 99999, 1.0], "basport": [1277, 145, 88, 560, 1.0],
	"dore": [1256, 276, 146, 99999, 1.0], "jardins": [1025, 722, 100, 99999, 1.0], "metro": [755, 177, 58, 99999, 1.0], "kairos": [498, 271, 52, 99999, 1.0]}
const VEILED := ["ferrailles", "neon", "kairos"]
const FARS := {"ferrailles": {}, "neon": {"neon": 1.0}, "basport": {"mid": {"water": 456.0}}, "dore": {"neon": 1.0}, "jardins": {"sway": 2.0, "neon": 0.5}}
const STREETS := {"ferrailles": {}, "neon": {}, "basport": {}, "dore": {"cloth": 1.6, "wet": Vector3(0, 1975, 238)},
	"jardins": {"sway": 1.7, "cloth": 1.8}, "metro": {"tubes": 1.0}, "kairos": {"acid": 1.0, "sway": 1.1}}
const BIRDS := {"ferrailles": [Color(0.10, 0.04, 0.10), 9, 70.0], "basport": [Color(0.62, 0.80, 0.82), 7, 90.0], "jardins": [Color(0.22, 0.07, 0.12), 14, 60.0], "dore": [Color(0.03, 0.10, 0.10), 8, 80.0]}

var t := 0
var hosts := {}


static func make(bg: Node2D, layers: Dictionary, res: float) -> Souffle:
	var w: String = G.world_id
	var v := Souffle.new()
	v.hosts = layers
	if SKIES.has(w):
		var q: Array = SKIES[w]
		var m := _mat(SKY.replace("VEIL_ON", "1.0" if w in VEILED else "0.0"), {"moon": Vector3(q[0], q[1], q[2]), "sea": float(q[3]), "amp": float(q[4])})
		for s in layers.sky.get_children():
			s.material = m
	for l in ["city", "mid"]:
		if layers.has(l):
			var p: Dictionary = FARS.get(w, {})
			var m := _mat(FAR, p.get(l, p if not p.has("mid") else {}))
			for s in layers[l].get_children():
				if s is Sprite2D and s.material == null:
					s.material = m
	var o: Node2D = layers.street
	for s in o.get_children():
		if s is Sprite2D and s.material == null:
			var p: Dictionary = STREETS.get(w, {}).duplicate()
			p["res"] = res
			p["org"] = s.position + o.position
			s.material = _mat(STREET, p)
	if w == "dore":
		v._wheel(o, res)
	# les effets dessinés vivent dans le calque qu'ils animent : ils en suivent la parallaxe
	for l in [["sky", v._draw_sky, false], ["city", v._draw_city, true], ["mid", v._draw_mid, true], ["street", v._draw_street, true]]:
		if layers.has(l[0]):
			var n := Node2D.new()
			if l[2]:
				var add := CanvasItemMaterial.new()
				add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
				n.material = add
			n.draw.connect(l[1].bind(n))
			n.position.y = -layers[l[0]].position.y if l[0] == "street" else 0.0
			layers[l[0]].add_child(n)
			v.add_to(n)
	bg.add_child(v)
	return v


static var _sh := {}
static func _mat(code: String, p: Dictionary) -> ShaderMaterial:
	if not _sh.has(code):
		_sh[code] = Shader.new()
		_sh[code].code = code
	var m := ShaderMaterial.new()
	m.shader = _sh[code]
	for k in p:
		m.set_shader_parameter(k, p[k])
	return m


var draws: Array = []
func add_to(n: Node2D) -> void:
	draws.append(n)


## la porte ronde du coffre du Don : ses verrous tournent cran par cran, la barre centrale en sens inverse
func _wheel(o: Node2D, res: float) -> void:
	var c := Vector2(8619, 250)
	for s in o.get_children():
		if not s is Sprite2D:
			continue
		var at: Vector2 = s.position + o.position
		var sz: Vector2 = s.texture.get_size() / res
		if not Rect2(at, sz).has_point(c):
			continue
		var n := Sprite2D.new()
		n.texture = s.texture
		n.centered = false
		n.region_enabled = true
		n.region_rect = Rect2((c - at - Vector2(104, 104)) * res, Vector2(208, 208) * res)
		n.scale = Vector2.ONE / res
		n.position = c - Vector2(104, 104) - o.position
		n.material = _mat(WHEEL, {"c": (c - at) * res, "r": 104.0 * res, "r2": 29.0 * res})
		o.add_child(n)
		return


func _process(_d: float) -> void:
	t += 1
	for n in draws:
		n.queue_redraw()


func _view(n: Node2D) -> float:
	# bord gauche de l'écran dans le repère du calque
	return G.game.cam_x - n.global_position.x if G.game != null else 0.0


func _seen(n: Node2D, x: float, m := 100.0) -> bool:
	var v := _view(n)
	return x > v - m and x < v + G.GAME_W + m


# --- ciel : vols d'oiseaux, éclairs lointains, avions
func _draw_sky(n: Node2D) -> void:
	if G.game == null:
		return
	var v := _view(n)
	var w: String = G.world_id
	if BIRDS.has(w):
		var q: Array = BIRDS[w]
		for f in 2:                                      # deux vols, à deux distances
			var way := 1.0 if f == 0 else -1.0
			var span: float = G.GAME_W + 420.0
			var bx := fposmod(t * (0.55 - f * 0.2) + f * 700.0 + 260.0, span * 1.35) - 210.0
			var by: float = q[2] + f * 34.0 + sin(t * 0.008 + f * 2.0) * 16.0
			for i in int(q[1]) / (f + 1):
				var side := 1.0 if i % 2 == 0 else -1.0
				var r := (i + 1) / 2
				var o := Vector2(bx - r * 13.0 + sin(t * 0.02 + i) * 3.0, by + side * r * 6.5 + sin(t * 0.03 + i * 1.7) * 2.5)
				if way < 0.0:
					o.x = G.GAME_W - o.x
				o.x += v
				var z := 3.6 - f * 1.3
				var flap := sin(t * 0.22 + i * 1.3) * z * 0.75
				n.draw_polyline(PackedVector2Array([o + Vector2(-z, -flap), o + Vector2(-z * 0.4, -z * 0.25), o, o + Vector2(z * 0.4, -z * 0.25), o + Vector2(z, -flap)]), q[0], 1.3)
	if w == "neon":
		var c := t % 640                                 # orage au loin : le ciel blanchit deux fois
		var a := 0.0
		if c < 26:
			a = [0.22, 0.05, 0.0, 0.16, 0.10, 0.06, 0.03][mini(c / 4, 6)]
		if a > 0.0:
			n.draw_rect(Rect2(v, 0, G.GAME_W, 330), Color(0.65, 0.75, 1.0, a))
	if w in ["metro", "dore", "neon"]:
		var x := fposmod(t * 0.42, G.GAME_W * 1.8) - 60.0       # un avion clignote, très haut
		if t % 44 < 7:
			n.draw_circle(Vector2(v + x, 34.0 + x * 0.03), 1.5, Color(1.0, 0.35, 0.3))
		n.draw_circle(Vector2(v + x + 3.0, 34.0 + x * 0.03), 0.8, Color(0.9, 0.95, 1.0, 0.9))


func _beam(n: Node2D, o: Vector2, a: float, len: float, wide: float, col: Color) -> void:
	var d := Vector2.from_angle(a)
	var e := d.orthogonal()
	for k in 3:
		var u := wide * (1.0 - k * 0.3)
		n.draw_primitive(PackedVector2Array([o - e * 1.5, o + e * 1.5, o + d * len + e * u, o + d * len - e * u]),
			PackedColorArray([col, col, Color(col, 0.0), Color(col, 0.0)]), PackedVector2Array())


func _smoke(n: Node2D, o: Vector2, col: Color, z := 1.0) -> void:
	for i in 10:
		var u := fposmod(t * 0.0034 + i / 10.0 + o.x * 0.013, 1.0)
		n.draw_circle(o + Vector2(u * u * 46.0 + sin(u * 7.0 + o.x + t * 0.01) * 3.0, -u * 48.0) * z, (2.0 + u * 11.0) * z, Color(col, col.a * (1.0 - u) * minf(1.0, u * 9.0)))


# --- ville lointaine
func _draw_city(n: Node2D) -> void:
	if G.game == null:
		return
	match G.world_id:
		"basport":
			for x in [783.0, 1311.0]:                    # les deux phares tournent
				if _seen(n, x, 420.0):
					var a: float = t * 0.016 + x
					var c: float = cos(a)
					_beam(n, Vector2(x, 105), 0.0 if c > 0.0 else PI, 60.0 + 360.0 * absf(c), 12.0 + 26.0 * absf(c), Color(1.0, 0.86, 0.45, 0.10 + 0.16 * absf(c)))
					n.draw_circle(Vector2(x, 105), 7.0 + 12.0 * pow(1.0 - absf(c), 6.0), Color(1.0, 0.9, 0.55, 0.22 + 0.4 * pow(1.0 - absf(c), 6.0)))
			for p in [Vector2(558, 128), Vector2(1532, 128), Vector2(28, 112)]:
				if _seen(n, p.x):
					_smoke(n, p, Color(0.35, 0.60, 0.58, 0.17))
		"dore":
			for i in 3:                                  # projecteurs de gala sur la ville
				var x := 240.0 + i * 620.0
				if _seen(n, x, 300.0):
					_beam(n, Vector2(x, 236), -PI * 0.5 + sin(t * 0.009 + i * 2.1) * 0.55, 330.0, 26.0, Color(1.0, 0.90, 0.55, 0.13))
		"neon":
			for i in 3:
				var x := 320.0 + i * 610.0
				if _seen(n, x, 300.0):
					_beam(n, Vector2(x, 190), -PI * 0.5 + sin(t * 0.011 + i * 2.4) * 0.6, 260.0, 20.0, [Color(1.0, 0.35, 0.8, 0.14), Color(0.35, 0.9, 1.0, 0.14), Color(0.7, 0.45, 1.0, 0.16)][i])
		"ferrailles":
			for i in 7:                                  # feux de position des tours en ruine
				var x := 60.0 + i * 251.0
				if _seen(n, x) and (t + i * 37) % 120 < 50:
					n.draw_circle(Vector2(x, 128 + (i * 29) % 40), 1.6, Color(1.0, 0.25, 0.15, 0.8))


# --- plan moyen
func _draw_mid(n: Node2D) -> void:
	if G.game == null:
		return
	match G.world_id:
		"neon":
			# circulation sur l'autoroute suspendue (elle se répète tous les 1366)
			for k in 3:
				for i in 7:
					var way := 1.0 if i % 2 == 0 else -1.0
					var x0 := 634.0 + k * 1250.0
					var x := x0 + fposmod(way * t * (1.8 + 0.5 * (i % 3)) + i * 137.0, 729.0)
					if _seen(n, x):
						var y := 82.0 + (0.0 if way > 0.0 else 3.0)
						var col := Color(1.0, 0.95, 0.75, 0.95) if way > 0.0 else Color(1.0, 0.2, 0.25, 0.95)
						n.draw_line(Vector2(x, y), Vector2(x - way * 16.0, y), Color(col, 0.35), 2.0)
						n.draw_rect(Rect2(x - 1.5, y - 1.0, 3.0, 2.0), col)
			# panneaux géants : des bandes de couleur y défilent
			for b in [[27, 715, 54, 28], [178, 703, 61, 31], [266, 735, 51, 24], [790, 735, 50, 24], [867, 703, 62, 31], [1025, 715, 54, 28]]:
				var r := Rect2(b[0] * 1.812, (b[1] - 677) * 1.812, b[2] * 1.812, b[3] * 1.812)
				if _seen(n, r.position.x, 130.0):
					for i in 5:
						var y := fposmod(t * 0.35 + i * r.size.y / 5.0, r.size.y)
						n.draw_rect(Rect2(r.position.x, r.position.y + y, r.size.x, minf(3.0, r.size.y - y)), Color(1.0, 0.55, 0.9, 0.16))
					var c := r.position + r.size * Vector2(0.5, 0.95)
					n.draw_arc(c, r.size.y * 0.5, PI, TAU, 16, Color(1.0, 0.8, 0.35, 0.35 + 0.2 * sin(t * 0.05)), 2.0)
		"ferrailles":
			for p in [Vector2(785, 181), Vector2(1089, 181), Vector2(2738, 181), Vector2(2434, 181)]:
				if _seen(n, p.x):                        # brasiers entre les épaves
					var f := 0.6 + 0.25 * sin(t * 0.23 + p.x) + 0.15 * sin(t * 0.61)
					for i in 4:
						n.draw_circle(p, 8.0 + i * 9.0, Color(1.0, 0.45, 0.12, 0.07 * f))
					for i in 6:
						var u := fposmod(t * 0.011 + i / 6.0, 1.0)
						n.draw_circle(p + Vector2(sin(u * 9.0 + i) * 6.0, -u * 60.0), 0.9, Color(1.0, 0.6, 0.2, 1.0 - u))
			for i in 4:                                  # un soudeur, quelque part dans la casse
				var x := 180.0 + i * 610.0
				var c := (t + i * 173) % 420
				if _seen(n, x) and c < 80 and (c * 7 + i) % 5 < 3:
					var o := Vector2(x, 168 + i * 7)
					n.draw_circle(o, 9.0, Color(0.5, 0.8, 1.0, 0.16))
					n.draw_circle(o, 2.0, Color(0.9, 1.0, 1.0, 0.9))
					for k in 5:
						var u := fposmod(c * 0.05 + k * 0.2, 1.0)
						n.draw_circle(o + Vector2((k - 2) * 9.0 * u, -8.0 * u + 26.0 * u * u), 0.8, Color(1.0, 0.8, 0.45, 1.0 - u))
		"dore":
			for i in 9:                                  # feux rouges au sommet des tours
				var x := 392.0 + i * 370.0
				if _seen(n, x) and (t + i * 23) % 100 < 42:
					n.draw_circle(Vector2(x, 70 + (i * 41) % 60), 1.6, Color(1.0, 0.3, 0.2, 0.8))


# --- la rue
func _draw_street(n: Node2D) -> void:
	if G.game == null:
		return
	var cx: float = G.game.cam_x
	var cy: float = G.game.cam_y
	match G.world_id:
		"jardins":
			for i in 22:                                 # pétales et feuilles portés par le vent
				var sp := 0.5 + (i % 5) * 0.16
				var x: float = cx + fposmod(i * 131.0 + t * sp * 1.6 - cx, G.GAME_W + 20.0) - 10.0
				var y: float = cy + fposmod(i * 71.0 + t * sp * 0.55 - cy, 300.0) + sin(t * 0.035 + i * 2.0) * 9.0
				var a: float = t * 0.06 * sp + i
				var d := Vector2(cos(a) * 2.6, sin(a * 1.4) * 1.5)
				n.draw_line(Vector2(x, y) - d, Vector2(x, y) + d, [Color(0.85, 0.30, 0.55, 0.75), Color(0.45, 0.65, 0.2, 0.7), Color(0.95, 0.65, 0.25, 0.65)][i % 3], 1.8)
		"metro":
			# une rame passe derrière le mur : ses fenêtres balaient le carrelage, la poussière tombe
			var c := t % 760
			if c < 150 and cx < 5400.0:
				for i in 6:
					var x := cx + G.GAME_W + 200.0 - c * 9.0 + i * 74.0
					if x > cx - 60.0 and x < cx + G.GAME_W + 60.0:
						for k in 3:
							var c0 := Color(1.0, 0.88, 0.55, 0.0)
							var c1 := Color(1.0, 0.88, 0.55, 0.065)
							var a := PackedVector2Array([Vector2(x - k * 6, cy + 60), Vector2(x + 34 + k * 6, cy + 60), Vector2(x + 26 + k * 6, cy + 150), Vector2(x - 8 - k * 6, cy + 150)])
							var b := PackedVector2Array([a[3], a[2], Vector2(x + 18 + k * 6, cy + 240), Vector2(x - 16 - k * 6, cy + 240)])
							n.draw_primitive(a, PackedColorArray([c0, c0, c1, c1]), PackedVector2Array())
							n.draw_primitive(b, PackedColorArray([c1, c1, c0, c0]), PackedVector2Array())
			for i in 24:
				var u := fposmod(t * 0.006 * (1.0 + (i % 4) * 0.3) + i * 0.37, 1.0)
				var k := 0.5 if c < 260 else 0.18
				n.draw_circle(Vector2(cx + fposmod(i * 97.0 - cx, G.GAME_W), cy + 60.0 + u * 190.0), 0.9, Color(0.85, 0.80, 0.65, k * sin(PI * u)))
		"dore":
			for i in 20:                                 # poussière d'or
				var x: float = cx + fposmod(i * 113.0 + t * 0.12 * (1 + i % 3) - cx, G.GAME_W)
				var y: float = cy + fposmod(i * 59.0 - t * 0.10 * (1 + i % 3) - cy, 260.0)
				n.draw_circle(Vector2(x, y), 0.9, Color(1.0, 0.82, 0.4, 0.30 + 0.28 * sin(t * 0.06 + i * 2.1)))
		"kairos":
			for i in 18:                                 # données qui montent dans l'air
				var x: float = cx + fposmod(floor(i * 47.0) * 3.0 - cx, G.GAME_W)
				var y: float = cy + fposmod(i * 67.0 - t * (0.35 + (i % 4) * 0.16) - cy, 260.0)
				var a := 0.22 + 0.18 * sin(t * 0.09 + i)
				n.draw_line(Vector2(x, y), Vector2(x, y + 5.0 + (i % 3) * 3.0), Color(0.45, 1.0, 0.65, a), 1.0)
