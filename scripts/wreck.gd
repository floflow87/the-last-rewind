class_name Wreck
extends Node2D
## ÉPAVE DE VOITURE posée au milieu de la rue : un obstacle qu'il faut contourner (ou sauter par-dessus).
## Image découpée dans le décor peint du Cimetière des carcasses, pour garder le même rendu.
## gx, gy = centre de l'emprise au sol ; l'emprise fait toute la longueur de la voiture et DEPTH de profondeur.

const SCALE := 0.8           # 213 px d'image -> ~170 unités de jeu (à l'échelle de Nyssa)
const DEPTH := 20.0          # épaisseur au sol (profondeur) de la carcasse
const HEIGHT := 40.0         # hauteur à dépasser en sautant pour passer au-dessus

static var _tex: Dictionary = {}
var gx := 0.0
var gy := 0.0
var tex: Texture2D
var flip := false
var half_w := 60.0
var bias := 0.0              # biais : la carcasse part en diagonale vers le fond (pente y par x)
var tilt := 0.0              # roulis : posée de travers (radians)


func setup(kind: String, x: float, y: float, flipped := false, slant := 0.0, roll_deg := 0.0) -> void:
	bias = slant
	tilt = deg_to_rad(roll_deg)
	if not _tex.has(kind):
		_tex[kind] = G.load_texture("res://assets/props/%s.png" % kind)
	tex = _tex[kind]
	gx = x
	gy = y
	flip = flipped
	half_w = tex.get_width() * SCALE * 0.5 - 6.0
	position = Vector2(gx, gy + DEPTH * 0.5)   # tri par y : le bord avant de la carcasse
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_to_group("wrecks")


## Emprise au sol : [gauche, droite, haut (fond), bas (devant)]
func box() -> Array:
	return [gx - half_w, gx + half_w, gy - DEPTH * 0.5, gy + DEPTH * 0.5]


## Repousse un personnage hors de l'emprise. Renvoie l'axe de sortie ("x", "y" ou "").
func push_out(f: Node2D, hw: float) -> String:
	if f.gz > HEIGHT:
		return ""     # il passe au-dessus en sautant
	# en biais : on travaille dans le repère de la carcasse (la profondeur suit la diagonale)
	var dy: float = bias * (f.gx - gx)
	f.gy -= dy
	var ax := _push_box(f, hw)
	f.gy += bias * (f.gx - gx)
	return ax


func _push_box(f: Node2D, hw: float) -> String:
	var b := box()
	var l: float = b[0] - hw
	var r: float = b[1] + hw
	if f.gx <= l or f.gx >= r or f.gy <= b[2] or f.gy >= b[3]:
		return ""
	var pen := [f.gx - l, r - f.gx, f.gy - b[2], b[3] - f.gy]
	var m := 0
	for i in 4:
		if pen[i] < pen[m]:
			m = i
	match m:
		0: f.gx = l
		1: f.gx = r
		2: f.gy = b[2]
		3: f.gy = b[3]
	return "x" if m < 2 else "y"


func _draw() -> void:
	var w := tex.get_width() * SCALE
	var h := tex.get_height() * SCALE
	var base_y := 1.0     # les roues posées sur le bord avant de l'emprise
	# ombre portée au sol sur toute l'emprise
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(Vector2(cos(a) * (half_w + 8), -DEPTH * 0.5 + sin(a) * (DEPTH * 0.5 + 3)))
	# biais : cisaillement vertical (l'arrière s'enfonce vers le fond), roulis autour des roues
	var shear := Transform2D(Vector2(1, bias), Vector2(0, 1), Vector2.ZERO)
	draw_set_transform_matrix(shear)
	draw_colored_polygon(pts, Color(0.04, 0.02, 0.08, 0.5))
	var flipx := Transform2D(tilt, Vector2(-1.0 if flip else 1.0, 1.0), 0.0, Vector2(0, base_y))
	draw_set_transform_matrix(shear * flipx)
	draw_texture_rect(tex, Rect2(-w / 2, -h, w, h), false)
	draw_set_transform(Vector2.ZERO)
	if G.debug:
		var b := box()
		draw_set_transform_matrix(Transform2D(Vector2(1, bias), Vector2(0, 1), Vector2.ZERO))
		draw_rect(Rect2(b[0] - gx, b[2] - position.y, b[1] - b[0], b[3] - b[2]), Color(1, 0.6, 0.1), false)
		draw_set_transform(Vector2.ZERO)
