class_name Vortex
extends Node2D
## LES TOURBILLONS PEINTS DANS LES DÉCORS se mettent à tourner : le grand portail du Pendule et les colonnes du réacteur (Cité Kairos),
## les cœurs d'or et les écrans crevés (Le Cœur). La peinture elle-même est aspirée en spirale, des bras de lumière s'enroulent,
## la poussière est happée depuis toute la salle. Ils s'emballent (kick) quand un boss se dévoile.

const GOLD := Color(1.0, 0.66, 0.22)
const TEAL := Color(0.25, 1.0, 0.92)
const LIME := Color(0.45, 1.0, 0.38)
## k : "portal" (la peinture tourne), "arms" (bras de lumière), "tube" (hélice qui monte) ; x, y : centre ; r : rayon ; ry : demi-hauteur
const LIST := {
	"kairos": [
		{"k": "portal", "x": 20339.0, "y": -575.0, "r": 83.0, "c1": TEAL, "c2": Color(0.35, 1.0, 0.6)},
		{"k": "tube", "x": 15086.0, "y": -568.0, "r": 74.0, "ry": 78.0, "c1": LIME, "c2": LIME},
		{"k": "tube", "x": 15743.0, "y": -568.0, "r": 74.0, "ry": 78.0, "c1": LIME, "c2": LIME},
		{"k": "tube", "x": 16400.0, "y": -568.0, "r": 74.0, "ry": 78.0, "c1": LIME, "c2": LIME}],
	"coeur": [
		{"k": "arms", "x": 1543.0, "y": 122.0, "r": 118.0, "sq": 0.8, "c1": TEAL, "c2": TEAL},
		{"k": "arms", "x": 12530.0, "y": 112.0, "r": 118.0, "sq": 0.8, "c1": TEAL, "c2": TEAL},
		{"k": "arms", "x": 9236.0, "y": 147.0, "r": 120.0, "sq": 0.72, "c1": GOLD, "c2": TEAL},
		{"k": "arms", "x": 11270.0, "y": 148.0, "r": 120.0, "sq": 0.72, "c1": GOLD, "c2": TEAL},
		{"k": "arms", "x": 14357.0, "y": 135.0, "r": 125.0, "sq": 0.72, "c1": GOLD, "c2": TEAL},
		{"k": "arms", "x": 15057.0, "y": 135.0, "r": 125.0, "sq": 0.72, "c1": GOLD, "c2": TEAL},
		{"k": "arms", "x": 18054.6, "y": -170.0, "r": 122.0, "sq": 0.9, "c1": GOLD, "c2": TEAL},
		{"k": "arms", "x": 18712.0, "y": -167.0, "r": 128.0, "sq": 1.0, "c1": GOLD, "c2": GOLD}]}

const HEAD := """shader_type canvas_item;
uniform vec2 c;          // centre dans la planche (pixels)
uniform vec2 r;          // rayons (pixels)
uniform float ph;        // avance du tourbillon
uniform vec3 c1;
uniform vec3 c2;
uniform float beat;
float lum(vec3 v) { return dot(v, vec3(0.3, 0.55, 0.15)); }
"""
const PORTAL := HEAD + """
vec3 whirl(sampler2D tx, vec2 ps, vec2 p, float d, float a, float f) {
	// la peinture s'enroule d'autant plus vite qu'elle est près de l'œil, et glisse vers lui
	float an = f * (0.5 + 1.5 * (1.0 - d) * (1.0 - d)) + ph * 0.10;
	float rr = min(d * (1.0 + 0.30 * f), 0.93);
	return texture(tx, (c + vec2(cos(a + an), sin(a + an)) * rr * r) * ps).rgb;
}
void fragment() {
	vec2 p = (floor(UV / TEXTURE_PIXEL_SIZE) + 0.5 - c) / r;
	float d = length(p);
	float a = atan(p.y, p.x);
	float f1 = fract(ph * 0.16);
	float f2 = fract(ph * 0.16 + 0.5);
	vec3 v = mix(whirl(TEXTURE, TEXTURE_PIXEL_SIZE, p, d, a, f1), whirl(TEXTURE, TEXTURE_PIXEL_SIZE, p, d, a, f2), abs(2.0 * f1 - 1.0));
	float bolt = smoothstep(0.55, 0.85, lum(v));
	v *= 1.0 + bolt * (0.35 * sin(TIME * 31.0 + a * 3.0) + 0.5 * beat);
	float w = a * 3.0 + 7.0 * log(d + 0.06) + ph * 1.5;
	float arm = pow(0.5 + 0.5 * sin(w), 4.0) + 0.5 * pow(0.5 + 0.5 * sin(w * 2.0 + 1.3), 8.0);
	float eye = smoothstep(0.10, 0.46 + 0.05 * beat, d);
	v += mix(c1, c2, d) * arm * eye * (0.30 + 0.25 * beat);
	v *= mix(0.35, 1.0, eye);
	v += c1 * 0.30 * smoothstep(0.90, 1.0, d) * (0.4 + beat);
	COLOR = vec4(v, 1.0 - smoothstep(0.985, 1.0, d));
}"""
const ARMS := HEAD + """
render_mode blend_add;
void fragment() {
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE * 0.5) * 2.0 + 1.0;
	vec2 p = (px - c) / r;
	float d = length(p);
	float a = atan(p.y, p.x);
	vec3 v = texture(TEXTURE, px * TEXTURE_PIXEL_SIZE).rgb;
	float hi = max(v.r, max(v.g, v.b));
	float sat = (hi - min(v.r, min(v.g, v.b))) / max(hi, 0.01);
	float paper = smoothstep(0.42, 0.55, hi) * (1.0 - smoothstep(0.22, 0.36, sat));      // toile de l'écran, marbre des colonnes : rien dessus
	float w = a * 2.0 + 6.0 * log(d + 0.08) + ph * 1.7;
	float arm = pow(0.5 + 0.5 * sin(w), 5.0) + 0.45 * pow(0.5 + 0.5 * sin(w * 2.0 + a + 0.8), 9.0);
	arm *= 0.75 + 0.25 * sin(d * 40.0 - ph * 5.0);
	float m = smoothstep(0.10, 0.26, d) * (1.0 - smoothstep(0.62, 1.0, d)) * (1.0 - paper);
	COLOR = vec4(mix(c1, c2, smoothstep(0.35, 0.85, d)) * arm * m * (0.30 + 0.75 * lum(v)) * (0.75 + 0.6 * beat), 1.0);
}"""
const TUBE := HEAD + """
render_mode blend_add;
void fragment() {
	vec2 px = floor(UV / TEXTURE_PIXEL_SIZE * 0.5) * 2.0 + 1.0;
	vec2 p = (px - c) / r;
	vec3 v = texture(TEXTURE, px * TEXTURE_PIXEL_SIZE).rgb;
	// deux hélices s'enroulent autour de la colonne : le ruban de devant est vif, celui de derrière plus pâle
	float x = clamp(p.x / 0.92, -1.0, 1.0);
	float h = asin(x);
	float front = pow(0.5 + 0.5 * sin(p.y * 9.0 - h + ph * 2.4), 9.0);
	float back = pow(0.5 + 0.5 * sin(p.y * 9.0 + h + 3.1416 + ph * 2.4), 14.0) * 0.4;
	float core = exp(-abs(p.x) * 9.0) * (0.35 + 0.5 * pow(0.5 + 0.5 * sin(p.y * 16.0 + ph * 5.0), 3.0));
	float m = (1.0 - smoothstep(0.90, 1.0, abs(p.x))) * (1.0 - smoothstep(0.80, 1.0, abs(p.y)));
	float glass = smoothstep(0.02, 0.16, v.g - max(v.r, v.b * 0.8));
	COLOR = vec4(c1 * (front + back + core) * m * glass * (0.42 + 0.35 * beat), 1.0);
}"""

## Le rideau d'énergie de la Déchirure, peint dans le ciel de plusieurs mondes : il ruisselle
const VEIL := """shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 w = UV / TEXTURE_PIXEL_SIZE * 0.5;
	float m = smoothstep(0.22, 0.55, min(c.g, c.b) - c.r);
	float col = fract(sin(floor(w.x / 9.0) * 12.9898) * 43758.5453);
	float run = pow(0.5 + 0.5 * sin(w.y * 0.05 - TIME * (2.0 + 2.5 * col) + col * 40.0), 6.0);
	float wave = pow(0.5 + 0.5 * sin(w.x * 0.012 - TIME * 0.9), 10.0);
	c.rgb *= 1.0 + m * (0.55 * run + 0.6 * wave - 0.14);
	c.rgb += vec3(0.05, 0.14, 0.13) * m * (run + wave);
	COLOR = c;
}"""
const VEILS := ["ferrailles", "neon", "kairos"]

static var kick := 0.0           # emballement (0 à 1)
var l: Array = []
var ph := 0.0
var t := 0
var glow: Node2D


static func veil(sky: Node2D) -> void:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = VEIL
	for sp in sky.get_children():
		sp.material = m


static func make(street: Node2D, res: float) -> Vortex:
	var v := Vortex.new()
	kick = 0.0
	var sh := {}
	for k in {"portal": PORTAL, "arms": ARMS, "tube": TUBE}:
		sh[k] = Shader.new()
	sh.portal.code = PORTAL
	sh.arms.code = ARMS
	sh.tube.code = TUBE
	for q0 in LIST[G.world_id]:
		var q: Dictionary = q0.duplicate()
		var rx: float = q.r
		var ry: float = q.get("ry", rx * float(q.get("sq", 1.0)))
		q["ry"] = ry
		q["sp"] = []
		for s in street.get_children():
			# la planche qui porte ce tourbillon (à cheval sur deux : une part chacune)
			var o: Vector2 = s.position + street.position
			var sz: Vector2 = s.texture.get_size() / res
			var box := Rect2(o, sz).intersection(Rect2(q.x - rx, q.y - ry, rx * 2.0, ry * 2.0))
			if box.size.x < 1.0 or box.size.y < 1.0:
				continue
			var n := Sprite2D.new()
			n.texture = s.texture
			n.centered = false
			n.region_enabled = true
			n.region_rect = Rect2((box.position - o) * res, box.size * res)
			n.scale = Vector2.ONE / res
			n.position = box.position
			n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			var m := ShaderMaterial.new()
			m.shader = sh[q.k]
			m.set_shader_parameter("c", (Vector2(q.x, q.y) - o) * res)
			m.set_shader_parameter("r", Vector2(rx, ry) * res)
			m.set_shader_parameter("c1", Vector3(q.c1.r, q.c1.g, q.c1.b))
			m.set_shader_parameter("c2", Vector3(q.c2.r, q.c2.g, q.c2.b))
			n.material = m
			v.add_child(n)
			q.sp.append(n)
		v.l.append(q)
	v.glow = Node2D.new()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	v.glow.material = add
	v.glow.draw.connect(v._draw_glow)
	v.add_child(v.glow)
	return v


func _process(_d: float) -> void:
	if G.game == null:
		return
	t += 1
	if Entree.on():
		kick = minf(1.0, kick + 0.012)
	else:
		kick = maxf(0.0, kick - 0.006)
	ph += (1.0 + 2.2 * kick) / 60.0 * 1.6
	var b := _beat()
	for q in l:
		var see := _see(q)
		for n in q.sp:
			n.visible = see
			if see:
				n.material.set_shader_parameter("ph", ph)
				n.material.set_shader_parameter("beat", b)
	glow.queue_redraw()


func _beat() -> float:
	return clampf(pow(0.5 + 0.5 * sin(t * 0.055), 4.0) * 0.8 + kick * 0.7, 0.0, 1.3)


func _see(q: Dictionary) -> bool:
	var m := float(q.r) * 2.2
	return q.x > G.game.cam_x - m and q.x < G.game.cam_x + G.GAME_W + m and absf(q.y - G.game.cam_y - 180.0) < 420.0


func _draw_glow() -> void:
	if G.game == null:
		return
	var b := _beat()
	for q in l:
		if not _see(q):
			continue
		var o := Vector2(q.x, q.y)
		var r: float = q.r
		var sq: float = float(q.ry) / r
		if q.k == "tube":
			# étincelles qui montent en tournant autour de la colonne
			for i in 22:
				var u := fposmod(ph * 0.22 + i * 0.618, 1.0)
				var a := i * 2.4 + ph * 2.6
				glow.draw_circle(o + Vector2(cos(a) * r * 0.8, (1.0 - 2.0 * u) * float(q.ry) * 0.86 + sin(a) * 6.0), 1.0 + 0.8 * (0.5 + 0.5 * sin(a)), Color(q.c1.lightened(0.4), 0.7 * sin(u * PI) * (0.35 + 0.65 * (0.5 + 0.5 * sin(a)))))
			continue
		# poussière happée : elle vient de loin, accélère et s'enroule jusqu'à l'œil
		var far := 1.9 if q.k == "portal" else 1.15
		for i in 34:
			var u := fposmod(ph * (0.10 + 0.05 * (i % 3)) + fposmod(sin(i * 12.9898) * 437.58, 1.0), 1.0)
			var tail := PackedVector2Array()
			for j in 5:
				var w := maxf(0.0, u - j * 0.014)
				var d := r * (0.16 + (far - 0.16) * pow(1.0 - w, 1.6))
				tail.append(o + Vector2.from_angle(-(i * 2.399 + 5.5 * w * w + ph * 0.1)) * Vector2(d, d * sq))
			glow.draw_polyline(tail, Color(q.c2.lerp(q.c1, u).lightened(0.3), 0.75 * minf(1.0, u * 5.0) * minf(1.0, (1.0 - u) * 6.0)), 1.4)
		if q.k != "portal":
			continue
		# le portail : halo, onde qui s'échappe, éclairs qui sautent du bord
		for i in 4:
			glow.draw_circle(o, r * (1.06 + i * 0.12), Color(q.c1, 0.020 + 0.030 * b))
		var wv := fposmod(t / 210.0, 1.0)
		glow.draw_arc(o, r * (1.0 + 0.9 * wv), 0, TAU, 64, Color(q.c1, 0.35 * (1.0 - wv) * (0.5 + b)), 3.0)
		for i in 3:
			var life := (t + i * 37) % (70 if kick < 0.3 else 28)
			if life < 9:
				var g := RandomNumberGenerator.new()
				g.seed = (t + i * 37) / (70 if kick < 0.3 else 28) * 7 + i * 101
				var a := g.randf() * TAU
				var pts := PackedVector2Array()
				for j in 8:
					pts.append(o + Vector2.from_angle(a + g.randf_range(-0.12, 0.12) + j * 0.05) * r * (0.92 + j * 0.11))
				glow.draw_polyline(pts, Color(q.c1, 0.35 * (1.0 - life / 9.0)), 5.0)
				glow.draw_polyline(pts, Color(0.9, 1.0, 1.0, 1.0 - life / 9.0), 1.5)
