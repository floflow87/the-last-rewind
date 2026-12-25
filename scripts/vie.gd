class_name Vie
extends Node2D
## LE DÉCOR QUI VIT (monde Le Cœur) : rien ne défile en parallaxe, alors tout bouge dans l'image.
## Les engrenages peints tournent, les débris flottent (planche vie.png, tools/build_coeur_vie.py), l'énergie court dans les fils,
## les lampes et les fourneaux tremblent, les rideaux ondulent, les cheminées fument, les cœurs battent.

const LIFE := """
uniform vec2 org;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec3 life(vec3 col, vec2 w) {
	// énergie turquoise : des impulsions courent le long des fils et des vitraux
	float m = smoothstep(0.10, 0.38, min(col.g, col.b) - col.r);
	float run = pow(0.5 + 0.5 * sin(w.x * 0.045 + w.y * 0.035 - TIME * 4.6), 5.0) + 0.6 * pow(0.5 + 0.5 * sin(w.x * 0.021 - w.y * 0.05 + TIME * 3.1), 8.0);
	col *= 1.0 + m * (0.75 * run - 0.18 + 0.10 * sin(TIME * 23.0 + w.x * 0.3));
	col += vec3(0.05, 0.16, 0.15) * m * run;
	// flammes, lampes, laiton en fusion : chacune tremble à son rythme
	float f = smoothstep(0.62, 0.92, col.r) * smoothstep(0.12, 0.42, col.r - col.b);
	float s = hash(floor(w / 70.0));
	col *= 1.0 + f * (0.16 * sin(TIME * (5.0 + 5.0 * s) + s * 40.0) + 0.10 * sin(TIME * 17.0 + s * 90.0 + w.y * 0.1));
	return col;
}
"""
const STREET := """shader_type canvas_item;
uniform float res;
varying vec2 wp;
""" + LIFE + """
bool velvet(vec3 c) { return c.r > 0.11 && c.b > c.r * 0.52 && c.r > c.g * 2.1; }
void vertex() { wp = VERTEX / res + org; }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (velvet(c.rgb)) {
		// velours : les plis ondulent, plus fort en bas
		float k = 1.0 + 1.6 * smoothstep(0.0, 200.0, wp.y);
		vec4 q = texture(TEXTURE, UV + vec2(sin(wp.y * 0.034 - TIME * 1.7 + wp.x * 0.018) * k * res * TEXTURE_PIXEL_SIZE.x, 0.0));
		if (velvet(q.rgb)) c.rgb = q.rgb;
		c.rgb *= 1.0 + 0.10 * sin(wp.x * 0.06 + wp.y * 0.02 - TIME * 1.7);
	}
	COLOR = vec4(life(c.rgb, wp), c.a);
}"""
const PIECE := """shader_type canvas_item;
uniform vec2 a0;
uniform vec2 c;
uniform float r;
uniform float sp;
uniform float mode;
uniform vec2 leg;
""" + LIFE + """
void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE - a0;
	vec2 q = p - c;
	float d = length(q);
	float al;
	vec2 src;
	if (mode < 0.5) {
		float t = TIME * abs(sp);
		if (r < 46.0) {                      // les petits battent la seconde, cran par cran
			float n = floor(t * 4.0);
			t = (n + smoothstep(0.0, 0.45, fract(t * 4.0))) / 4.0;
		}
		float a = -t * sign(sp);
		src = c + mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q;
		al = 1.0 - smoothstep(r - 2.0, r + 1.0, d);
		if (leg.y > 0.0 && q.y > 4.0 && abs(q.x - leg.x) < leg.y) al = 0.0;
	} else {
		float k = 1.0 - smoothstep(r * 0.85, r * 1.32, d);
		float a = 0.045 * sin(TIME * 0.8 + sp * 5.0) * k;
		vec2 o = vec2(sin(TIME * 0.55 + sp * 9.0) * 5.0, sin(TIME * 0.95 + sp * 7.0) * 9.0) * k;
		src = c + mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (q - o);
		al = smoothstep(0.0, 0.12, k);
	}
	vec4 t = texture(TEXTURE, (src + a0) * TEXTURE_PIXEL_SIZE);
	COLOR = vec4(life(t.rgb, org + p * 0.5), t.a * al);
}"""
const SMOKE := [Vector2(1961, 14), Vector2(2167, 33), Vector2(2387, 6), Vector2(2675, 8), Vector2(2887, 35), Vector2(3108, 6), Vector2(3302, 40), Vector2(3517, 23), Vector2(3650, 47), Vector2(4089, 47), Vector2(4221, 26), Vector2(4437, 40)]
const STEAM := [Vector2(6566, 188), Vector2(6965, 205), Vector2(7555, 150), Vector2(7788, 150), Vector2(8366, 205), Vector2(8766, 188), Vector2(8995, 135), Vector2(9665, 135), Vector2(10190, 145), Vector2(10316, 145), Vector2(10835, 125), Vector2(11512, 135), Vector2(17780, -175), Vector2(18330, -175)]
const CORES := [[9236, 147, 1.0], [11270, 148, 1.0], [14357, 135, 1.0], [15057, 135, 1.0], [18054.6, -170, 1.1], [18712, -167, 1.4], [9935, 123, 0.9], [10571, 123.5, 0.9]]

var parts: Array = []
var glow: Node2D
var t := 0


static func make(street: Node2D, res: float) -> Vie:
	var v := Vie.new()
	v.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var sh := Shader.new()
	sh.code = STREET
	for s in street.get_children():
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("res", res)
		m.set_shader_parameter("org", s.position + street.position)
		s.material = m
	var ps := Shader.new()
	ps.code = PIECE
	var tx := G.load_texture(G.lvl_dir() + "vie.png")
	var i := 0
	for q in G.load_json(G.lvl_dir() + "vie.json"):
		var sp := Sprite2D.new()
		sp.texture = tx
		sp.centered = false
		sp.region_enabled = true
		sp.region_rect = Rect2(q.a[0], q.a[1], q.a[2], q.a[2])
		sp.scale = Vector2.ONE * 0.5
		sp.position = Vector2(q.ox, q.oy)
		var m := ShaderMaterial.new()
		m.shader = ps
		m.set_shader_parameter("a0", Vector2(q.a[0], q.a[1]))
		m.set_shader_parameter("c", Vector2(q.x - q.ox, q.y - q.oy) * 2.0)
		m.set_shader_parameter("r", float(q.r) * 2.0)
		m.set_shader_parameter("org", Vector2(q.ox, q.oy))
		m.set_shader_parameter("mode", 0.0 if q.k == "gear" else 1.0)
		var way := 1.0 if i % 2 == 0 else -1.0
		m.set_shader_parameter("sp", way * clampf(26.0 / float(q.r), 0.28, 1.3) if q.k == "gear" else fposmod(i * 0.618, 1.0))
		if q.k == "gear":
			m.set_shader_parameter("leg", Vector2(q.leg[0], q.leg[1]) * 2.0)
		sp.material = m
		v.add_child(sp)
		v.parts.append(sp)
		i += 1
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
	var cx: float = G.game.cam_x
	for s in parts:
		s.visible = s.position.x < cx + G.GAME_W + 30.0 and s.position.x + s.region_rect.size.x * 0.5 > cx - 30.0
	glow.queue_redraw()


func _in(x: float, m := 90.0) -> bool:
	return x > G.game.cam_x - m and x < G.game.cam_x + G.GAME_W + m


func _draw_glow() -> void:
	if G.game == null:
		return
	var g := glow
	# les cœurs battent ; des arcs de lumière tournent dans leurs anneaux
	for c in CORES:
		if not _in(c[0], 160.0):
			continue
		var o := Vector2(c[0], c[1])
		var beat := pow(0.5 + 0.5 * sin(t * 0.075), 4.0) + 0.6 * pow(0.5 + 0.5 * sin(t * 0.075 - 0.9), 6.0)
		for i in 5:
			g.draw_circle(o, (16.0 + i * 15.0 + 7.0 * beat) * float(c[2]), Color(1.0, 0.55, 0.14, 0.035 + 0.035 * beat))
		for i in 4:
			var r := (20.0 + i * 12.0) * float(c[2])
			var a := t * 0.021 * (1.0 if i % 2 == 0 else -1.0) * (1.5 - i * 0.22) + i
			for k in 3:
				g.draw_arc(o, r, a + TAU * k / 3.0, a + TAU * k / 3.0 + 0.55, 10, Color(1.0, 0.72, 0.28, 0.20 + 0.14 * beat), 3.0)
	# cheminées du film muet
	for s in SMOKE:
		if _in(s.x):
			for i in 9:
				var u := fposmod(t * 0.0045 + i / 9.0 + s.x * 0.01, 1.0)
				g.draw_circle(s + Vector2(sin(u * 5.0 + s.x) * 5.0 + u * 26.0, -u * 62.0), 3.0 + u * 13.0, Color(0.75, 0.75, 0.75, 0.13 * (1.0 - u) * minf(1.0, u * 8.0)))
	# jets de vapeur aux joints des tuyaux
	for s in STEAM:
		if _in(s.x):
			var c := fposmod(t + s.x * 7.0, 210.0)
			if c < 70.0:
				var way := 1.0 if int(s.x) % 2 == 0 else -1.0
				for i in 8:
					var u := fposmod(t * 0.03 + i / 8.0, 1.0)
					g.draw_circle(s + Vector2(way * u * 46.0, -u * u * 34.0), 2.0 + u * 11.0, Color(0.8, 0.9, 0.9, 0.16 * (1.0 - u) * minf(1.0, (70.0 - c) / 15.0)))
	# projecteurs de plateau qui balaient les façades du film muet
	for i in 4:
		var x: float = 2250.0 + i * 620.0 + sin(t * 0.0085 + i * 1.9) * 260.0
		if _in(x, 140.0):
			var y := 95.0 + sin(t * 0.013 + i) * 45.0
			for k in 4:
				g.draw_set_transform(Vector2(x, y), 0.0, Vector2(1.0, 0.86))
				g.draw_circle(Vector2.ZERO, 62.0 - k * 6.0, Color(1, 1, 0.94, 0.045))
			g.draw_set_transform(Vector2.ZERO)
	# l'écran crevé du Paladium et celui du montage : un vieux projecteur y vacille
	for s in [Rect2(1364, 22, 372, 192), Rect2(12341, 20, 372, 186)]:
		if s.end.x > G.game.cam_x and s.position.x < G.game.cam_x + G.GAME_W:
			g.draw_rect(s, Color(1.0, 0.95, 0.8, 0.03 + 0.05 * absf(sin(t * 0.9)) * absf(sin(t * 0.17))))
			if t % 90 < 5:
				g.draw_line(Vector2(s.position.x + fposmod(t * 53.0, s.size.x), s.position.y), Vector2(s.position.x + fposmod(t * 53.0, s.size.x), s.end.y), Color(1, 1, 1, 0.3), 1.0)
	# poussières dans la lumière
	for i in 26:
		var x: float = G.game.cam_x + fposmod(i * 97.0 + t * (0.12 + (i % 5) * 0.05) - G.game.cam_x, G.GAME_W)
		var y: float = G.game.cam_y + fposmod(i * 53.0 - t * 0.09 * (1 + i % 3), 240.0)
		g.draw_circle(Vector2(x, y + sin(t * 0.02 + i) * 6.0), 0.8 + (i % 3) * 0.3, Color(1.0, 0.92, 0.7, 0.20 + 0.16 * sin(t * 0.05 + i * 2.0)))
