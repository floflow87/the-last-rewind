class_name Pickup
extends Node2D
## OBJET AU SOL : nourriture (vie) ou Éclat (super + score). Nyssa se baisse pour le ramasser (J dessus).

const HEAL := {"chicken": 60, "can": 25}
static var _tex: Dictionary = {}
var kind := "can"
var gx := 0.0
var gy := 0.0
var gz := 0.0
var vz := 3.0
var vx := 0.0
var t := 0
var life := -1               # les Éclats finissent par s'éteindre


func setup(k: String, x: float, y: float) -> void:
	kind = k
	gx = x
	gy = clampf(y, G.FLOOR_TOP + 2, G.FLOOR_BOTTOM - 2)
	add_to_group("pickups")
	if k == "eclat":
		vz = randf_range(3.0, 5.0)
		vx = randf_range(-1.2, 1.2)
		life = 60 * 12
	if not _tex.has(k):
		# images Higgsfield, 3 fois plus détaillées que leur taille à l'écran
		_tex[k] = G.load_texture("res://assets/props/%s_hd.png" % k)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	position = Vector2(roundf(gx), roundf(gy))


func collect(p) -> void:
	if kind == "eclat":
		G.shards += 1
		G.score += 100
		p.meter = mini(G.METER_MAX, p.meter + 15)
		G.game.fx_text(gx, gy, 30, "+1 ÉCLAT", G.C_STATIQUE)
	else:
		p.hp = mini(p.hp_max, p.hp + HEAL[kind])
		G.game.fx_text(gx, gy, 30, "+%d" % HEAL[kind], Color(0.4, 1, 0.5))
	queue_free()


func _physics_process(_d: float) -> void:
	t += 1
	if gz > 0 or vz > 0:
		vz -= 0.35
		gz = maxf(0.0, gz + vz)
		gx += vx
		if gz == 0.0:
			vz = 0.0
			vx = 0.0
	if gz > 0:
		gx = clampf(gx, G.arena_l + 8, G.arena_r - 8)   # projeté : il retombe dans l'écran
	else:
		gx = minf(gx, G.arena_r - 8)
		if gx < G.arena_l - 16:
			queue_free()                 # laissé derrière quand l'écran avance : il disparaît
			return
	position = Vector2(roundf(gx), roundf(gy))
	if life > 0:
		life -= 1
		if life == 0:
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(0, -2), Vector2(8, 0), Vector2(0, 2)]), Color(0, 0, 0, 0.4))
	var bob := 0.0 if gz > 0 else roundf(sin(t * 0.1) * 1.0)
	var a := 1.0 if (t / 20) % 4 != 0 else 0.75
	if life > 0 and life < 120 and (t / 4) % 2 == 0:
		a = 0.3
	var tex: Texture2D = _tex[kind]
	var sz := tex.get_size() / 3.0
	var top := Vector2(-sz.x / 2.0, -sz.y - gz - 1 + bob)
	if kind == "eclat":
		# cristal de Résonance : halo turquoise qui pulse, éclat blanc de temps en temps
		var c := top + sz * 0.5
		draw_circle(c, 7.0 + sin(t * 0.15), Color(G.C_STATIQUE, 0.18 * a))
		draw_texture_rect(tex, Rect2(top, sz), false, Color(1, 1, 1, a))
		if (t / 6) % 5 == 0:
			draw_line(c + Vector2(-6, -5), c + Vector2(-3, -5), Color(1, 1, 1, a))
		return
	draw_texture_rect(tex, Rect2(top, sz), false, Color(1, 1, 1, a))
