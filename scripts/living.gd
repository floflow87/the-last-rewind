class_name Living
extends Sprite2D
## EAU ET FEU DU DÉCOR : un morceau découpé dans le décor peint (tools/build_jardins.py, "living" d'ambient.json), animé par-dessus.
## "fall" : chute d'eau qui coule ; "sea" : le mur de mer à l'horizon, plus lent ; "fire" : la flamme d'un brasero.

const CODE := """shader_type canvas_item;
uniform int mode = 0;
uniform float seed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
// deux copies de l'eau descendent en se relayant : on ne voit jamais la reprise
vec3 slide(sampler2D tx, vec2 uv, vec2 ps, float len, float rate, float col) {
	float p = fract(TIME * rate + col);
	float q = fract(p + 0.5);
	vec3 a = texture(tx, vec2(uv.x, max(uv.y - floor(p * len) * ps.y, ps.y))).rgb;
	vec3 b = texture(tx, vec2(uv.x, max(uv.y - floor(q * len) * ps.y, ps.y))).rgb;
	return mix(a, b, abs(p * 2.0 - 1.0));
}
void fragment() {
	vec2 ps = TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV / ps);
	if (mode == 2) {
		// flamme : la base tient dans la vasque, les langues ondulent, s'étirent et retombent
		float tm = floor(TIME * 15.0) / 15.0 + seed;
		float up = 1.0 - UV.y;
		vec2 uv = UV;
		uv.x += (sin(UV.y * 9.0 + tm * 8.0) * 0.055 + sin(UV.y * 21.0 + tm * 13.0) * 0.028) * smoothstep(0.08, 0.8, up);
		uv.y = 1.0 - up * (1.06 + 0.13 * sin(tm * 9.0) + 0.09 * sin(tm * 14.3 + UV.x * 7.0));
		vec4 c = uv.y < 0.0 || uv.x < 0.0 || uv.x > 1.0 ? vec4(0.0) : texture(TEXTURE, uv);
		c.rgb *= 1.0 + 0.1 * sin(tm * 11.0 + UV.y * 5.0);
		COLOR = c;
	} else {
		float a = smoothstep(0.05, 0.9, texture(TEXTURE, UV).a);
		vec3 c;
		if (mode == 1) {
			vec2 uv = UV + vec2(sin(px.y * 0.13 + TIME * 1.1) * 1.6 * ps.x, 0.0);
			c = slide(TEXTURE, uv, ps, 22.0, 0.42, hash(vec2(floor(px.x / 46.0), 3.0)) * 0.12);
			c *= 1.0 + 0.09 * sin(TIME * 1.7 + px.x * 0.021) + 0.05 * sin(px.y * 0.2 - TIME * 4.0);
		} else {
			c = slide(TEXTURE, UV, ps, 26.0, 2.1, hash(vec2(floor(px.x / 3.0), seed)) * 0.35);
			// filets d'écume qui tombent
			float cx = floor(px.x / 2.0);
			float v = 62.0 + 26.0 * hash(vec2(cx, seed + 5.0));
			float n = hash(vec2(cx, floor((px.y - TIME * v) / 9.0) + seed));
			c = n > 0.84 ? mix(c, vec3(max(max(c.r, c.g), c.b)) * vec3(1.12, 1.24, 1.28), 0.5) : (n < 0.13 ? c * 0.8 : c);
		}
		COLOR = vec4(c, a);
	}
}"""
static var _sh: Shader


static func make(d: Dictionary, res: float) -> Living:
	if _sh == null:
		_sh = Shader.new()
		_sh.code = CODE
	var s := Living.new()
	s.texture = G.load_texture(G.lvl_dir() + str(d.img) + ".png")
	s.centered = false
	s.scale = Vector2.ONE / res
	s.position = Vector2(float(d.x), float(d.y))
	var m := ShaderMaterial.new()
	m.shader = _sh
	m.set_shader_parameter("mode", {"fall": 0, "sea": 1, "fire": 2}[d.mode])
	m.set_shader_parameter("seed", fposmod(float(d.x) * 0.37, 11.0))
	s.material = m
	return s
