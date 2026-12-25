class_name InkScene
extends Node2D
## ULTRA de Maître Bu, « Le Coup du Vide » : le décor devient une feuille de papier de riz, les ennemis des
## silhouettes d'encre ; des coups de pinceau traversent l'écran, puis un sceau rouge signe le tableau.
## Ce nœud porte le papier (derrière les personnages) ; `over` porte l'encre (devant).

const PAPER := preload("res://assets/fx/encre_papier.png")
const STROKE := preload("res://assets/fx/encre_trait.png")
const BLOT := preload("res://assets/fx/encre_tache.png")
const CUT := preload("res://assets/fx/encre_lame.png")
const MOON := preload("res://assets/fx/encre_lune.png")
const SEAL := preload("res://assets/fx/encre_sceau.png")
const INK := Color(0.07, 0.06, 0.08)
const ANGLES := [-0.32, 0.46, -0.78, 0.1, 0.86, -0.12, 0.62, -0.5]

var over := Node2D.new()
var paper := 0.0             # 0 = décor normal, 1 = papier
var calm := 1.0              # l'encre pâlit quand Bu lisse sa barbe
var strokes: Array = []      # {tex, p (écran), rot, w, h, t, flip}
var seal_t := -1
var seal_x := 548.0
var _tint: Array = []        # [nœud, couleur d'origine]
var _hid: Array = []


static func open(g: Node2D, hero: Node2D) -> InkScene:
	var k := InkScene.new()
	hero.z_index = 1          # devant l'encre
	g.add_child(k)
	g.move_child(k, g.world.get_index())
	g.add_child(k.over)
	g.move_child(k.over, g.world.get_index() + 1)
	k.over.draw.connect(k._draw_over)
	for n in g.world.get_children():
		if not n is CanvasItem or n == hero:      # les coéquipiers sortent du tableau : Bu y est seul
			continue
		if n is Enemy:
			k._tint.append([n, n.modulate])
		elif n.visible:
			k._hid.append(n)
	return k


func tick(cam: Vector2) -> void:
	modulate = Color.WHITE       # le papier échappe à la pénombre de l'ULTRA
	position = cam
	over.position = cam
	for t in _tint:
		if is_instance_valid(t[0]):
			t[0].modulate = t[1].lerp(Color(INK, t[1].a), paper)
	if paper >= 1.0:
		for n in _hid:
			if is_instance_valid(n):
				n.visible = false
	for s in strokes:
		s.t += 1
	if seal_t >= 0:
		seal_t += 1
	queue_redraw()
	over.queue_redraw()


## grand trait qui traverse tout l'écran en passant par p
func stroke(p: Vector2, i: int) -> void:
	var d := Vector2.from_angle(ANGLES[i % ANGLES.size()])
	var mid := p + d * (Vector2(320, 180) - p).dot(d)            # le trait est centré sur l'écran
	strokes.append({"tex": STROKE, "p": mid, "rot": d.angle(), "w": 860.0, "h": 92.0 + (i % 3) * 22.0, "t": 0, "flip": i % 2 == 1})
	strokes.append({"tex": [BLOT, CUT, MOON][i % 3], "p": p, "rot": i * 1.3, "w": 84.0 + (i % 2) * 26.0, "h": 0.0, "t": -3, "flip": false})


func blot(p: Vector2, w: float) -> void:
	strokes.append({"tex": BLOT, "p": p, "rot": p.x, "w": w, "h": 0.0, "t": 0, "flip": false})


## le tableau s'efface, les couleurs reviennent
func close() -> void:
	for t in _tint:
		if is_instance_valid(t[0]):
			t[0].modulate = t[1]
	for n in _hid:
		if is_instance_valid(n):
			n.visible = true
	_tint = []
	_hid = []
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 0.0, 0.18)
	tw.tween_property(over, "modulate:a", 0.0, 0.45)
	tw.chain().tween_callback(func():
		over.queue_free()
		queue_free())


func _draw() -> void:
	if paper > 0.0:
		draw_texture_rect(PAPER, Rect2(-20, -12, 680, 383), false, Color(1, 1, 1, paper))


func _draw_over() -> void:
	for s in strokes:
		if s.t < 0:
			continue
		var tx: Texture2D = s.tex
		var ts := tx.get_size()
		var w: float = s.w
		var h: float = s.h if s.h > 0.0 else w * ts.y / ts.x
		var grow := 1.0
		var k := 1.0
		if s.h > 0.0:
			k = ease(clampf(s.t / 6.0, 0.05, 1.0), 0.5)       # le pinceau file d'un bord à l'autre
		else:
			grow = lerpf(0.4, 1.0, ease(clampf(s.t / 5.0, 0.0, 1.0), 0.4))
		var a: float = calm if s.h > 0.0 else lerpf(1.0, calm, 0.5)
		over.draw_set_transform(s.p, s.rot + (PI if s.flip else 0.0), Vector2(grow, grow))
		over.draw_texture_rect_region(tx, Rect2(-w * 0.5, -h * 0.5, w * k, h), Rect2(0, 0, ts.x * k, ts.y), Color(1, 1, 1, a))
	if seal_t >= 0:
		var z := lerpf(2.2, 1.0, ease(clampf(seal_t / 6.0, 0.0, 1.0), 2.0))
		over.draw_set_transform(Vector2(seal_x, 246), -0.07, Vector2(z, z))
		over.draw_texture_rect(SEAL, Rect2(-46, -46, 92, 92), false, Color(1, 1, 1, clampf(seal_t / 4.0, 0.0, 1.0)))
	over.draw_set_transform(Vector2.ZERO)
