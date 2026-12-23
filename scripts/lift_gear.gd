class_name LiftGear
extends Node2D
## TREUIL du monte-charge et des ascenseurs jumeaux : engrenages, poulies et câbles (roues Higgsfield, planche 23_roues).
## Rien n'est joué en boucle : tout tourne d'après le chemin réellement parcouru par la plateforme (travel, en unités),
## dans un sens à la montée, dans l'autre à la descente, et s'arrête avec elle.

const AXIS := -129.0         # hauteur de la traverse (0 = bord arrière du plancher)
const MID := 320.0
const RATIO := 1.8           # démultiplication du treuil
var travel := 0.0
var back_y := 276.8
var tx := {}


func setup(dir: String, back: float) -> void:
	back_y = back
	for n in ["roue_engrenage", "roue_poulie", "roue_acier", "roue_pignon", "treuil_traverse", "treuil_support"]:
		tx[n] = G.load_texture(dir + n + ".png")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func turn(d: float) -> void:
	travel += d
	queue_redraw()


func _wheel(n: String, c: Vector2, a: float, sq := 1.0, k := 1.0) -> void:
	var t: Texture2D = tx[n]
	# ombre portée sur la gaine, puis la roue (sq : vue de trois quarts)
	var s := Vector2(t.get_width(), t.get_height()) / 4.0 * k
	for p in 2:
		draw_set_transform_matrix(Transform2D(Vector2(sq, 0), Vector2(0, 1), c + (Vector2(3, 4) if p == 0 else Vector2.ZERO)) * Transform2D(a, Vector2.ZERO))
		draw_texture_rect(t, Rect2(-s * 0.5, s), false, Color(0, 0, 0, 0.38) if p == 0 else Color.WHITE)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Câble torsadé : ses torons défilent avec la charge
func _rope(x: float, y0: float, y1: float, dir: float) -> void:
	draw_rect(Rect2(x - 1.7, y0, 3.4, y1 - y0), Color(0.09, 0.07, 0.07))
	draw_rect(Rect2(x - 1.1, y0, 2.2, y1 - y0), Color(0.42, 0.36, 0.29))
	var y := y0 + fposmod(travel * dir, 5.0)
	while y < y1 - 2.0:
		draw_line(Vector2(x - 1.2, y + 2.0), Vector2(x + 1.2, y), Color(0.17, 0.13, 0.12), 1.0)
		y += 5.0


func _draw() -> void:
	var a := travel * RATIO / 36.0
	var top := -330.0
	for s: float in [-1.0, 1.0]:
		_rope(MID + s * (140.0 + 22.5), top, AXIS, s)
		_rope(MID + s * (140.0 - 22.5), top, AXIS, -s)
		_rope(MID + s * (MID - 72.5) - 15.5, top, -141.0, 1.0)
		_rope(MID + s * (MID - 72.5) + 15.5, top, -141.0, -1.0)
	draw_texture_rect(tx.treuil_traverse, Rect2(MID - 202.0, AXIS - 10.0, 404.0, 20.0), false)
	for s: float in [-1.0, 1.0]:
		_wheel("roue_poulie", Vector2(MID + s * 140.0, AXIS), travel / 22.5 * s)
		_wheel("roue_acier", Vector2(MID + s * 84.0, AXIS), a * 48.0 / 32.0)
		_wheel("roue_pignon", Vector2(MID + s * 48.0, AXIS), -a * 48.0 / 16.0 + PI / 16.0)
		_wheel("roue_poulie", Vector2(MID + s * (MID - 72.5), -141.0), travel / 19.0 * s, 0.72, 0.92)
	_wheel("roue_engrenage", Vector2(MID, AXIS), a)
	for q: Array in [[0.0, 5.5], [-84.0, 4.2], [84.0, 4.2], [-140.0, 3.6], [140.0, 3.6], [-48.0, 2.6], [48.0, 2.6]]:
		var c := Vector2(MID + float(q[0]), AXIS)
		draw_circle(c, float(q[1]), Color(0.16, 0.1, 0.08))
		draw_circle(c, float(q[1]) - 1.0, Color(0.72, 0.5, 0.24))
		draw_circle(c + Vector2(-0.8, -0.8), float(q[1]) * 0.35, Color(0.96, 0.82, 0.5))
	draw_texture_rect(tx.treuil_support, Rect2(0.0, 100.0 - back_y, 640.0, 80.0), false)
