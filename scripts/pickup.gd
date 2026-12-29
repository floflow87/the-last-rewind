class_name Pickup
extends Node2D
## OBJET AU SOL : nourriture (vie), Éclat (super + score) ou arme (barre de fer). On se baisse pour le ramasser.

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
var pull := 0.0              # vitesse de l'Éclat attiré par le héros
var uses := 8                # barre de fer : coups restants
var placed := false          # posé dans le niveau (pas lâché) : il attend plus loin, hors de l'écran


var hero := ""               # tenue : l'Égaré qui la portera


func setup(k: String, x: float, y: float) -> void:
	if k.begins_with("outfit:"):
		hero = k.trim_prefix("outfit:")
		k = "outfit"
	kind = k
	gx = x
	gy = clampf(y, G.band(x, y).x + 2, G.band(x, y).y - 2)
	add_to_group("pickups")
	if k == "eclat":
		vz = randf_range(3.0, 5.0)
		vx = randf_range(-1.2, 1.2)
		life = 60 * 12
	if k in ["reel", "outfit"]:
		vz = 4.0
		vx = randf_range(-0.6, 0.6)
	if k == "outfit":
		_tex[k] = G.load_texture("res://assets/ui/%s_t2_portrait.png" % hero)
	if not _tex.has(k):
		# images Higgsfield, 3 fois plus détaillées que leur taille à l'écran
		_tex[k] = G.load_texture("res://assets/props/%s_hd.png" % k)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	position = Vector2(roundf(gx), roundf(gy))


func collect(p) -> void:
	if kind == "bar":
		p.take_weapon("bar", uses)
		queue_free()
		return
	if kind == "reel":
		var secret := G.freed.has("muet")
		G.find_reel(G.world_id)
		if G.freed.has("muet") and not secret:
			G.game.fx_text(gx, gy, 62, "LE MUET SORT DE L'OMBRE !", Color.WHITE)
		G.game.fx_text(gx, gy, 40, "BOBINE RETROUVÉE !", G.C_ECLAT)
		G.game.fx_text(gx, gy, 24, "À voir au Paladium", Color("cbc2f7"))
		queue_free()
		return
	if kind == "outfit":
		Audio.cue("hero_ok", -1.0, 0.0)
		G.win_outfit(hero)
		G.game.outfit_won(hero)
		queue_free()
		return
	if kind == "eclat":
		Audio.cue("eclat", -2.0, 0.08)
		G.shards += G.ECLAT_VAL
		if G.pidx_of(p) >= 0:
			G.pshards[G.pidx_of(p)] += G.ECLAT_VAL
		G.add_shards(G.ECLAT_VAL)
		G.add_score(100, p)
		p.meter = mini(G.METER_MAX, p.meter + 5)
		G.game.fx_text(gx, gy, 30, Txt.t("+%d ÉCLATS") % G.ECLAT_VAL, G.C_ECLAT)
	else:
		Audio.cue("food", -1.0)
		p.ate = true
		p.hp = mini(p.hp_max, p.hp + HEAL[kind])
		G.game.fx_text(gx, gy, 30, "+%d" % HEAL[kind], Color(0.4, 1, 0.5))
	queue_free()


## Les Éclats viennent d'eux-mêmes : de près pendant le combat, de partout dès que la vague est nettoyée
func _seek() -> bool:
	if t < 40 or G.game == null:
		return false
	var best = null
	var bd := 90.0 if G.game.locked and not G.game.finished else 9999.0
	for p in G.game.players:
		if is_instance_valid(p) and p.state != G.ST.DEAD and p.lives > 0:
			var dd := Vector2(p.gx - gx, (p.gy - gy) * 2.0).length()
			if dd < bd:
				bd = dd
				best = p
	if best == null:
		return false
	var d := Vector2(best.gx - gx, best.gy - gy)
	pull = minf(pull + 0.35, 9.0)
	if d.length() <= pull + 6.0:
		collect(best)
		return true
	d = d.normalized() * pull
	gx += d.x
	gy += d.y
	gz = lerpf(gz, best.gz + 16.0, 0.2)
	vz = 0.0
	position = Vector2(roundf(gx), roundf(gy))
	queue_redraw()
	return true


func _physics_process(_d: float) -> void:
	if G.game != null and G.game.ultra_frozen(self):
		return
	t += 1
	if kind == "eclat" and _seek():
		return
	if gz > 0 or vz > 0:
		vz -= 0.35
		gz = maxf(0.0, gz + vz)
		gx += vx
		if gz == 0.0:
			vz = 0.0
			vx = 0.0
	if gz > 0:
		gx = clampf(gx, G.arena_l + 8, G.arena_r - 8)   # projeté : il retombe dans l'écran
	elif kind == "outfit":
		if gx < G.arena_l + 20.0:         # on ne perd pas une tenue : elle suit le bord de l'écran
			gx = G.arena_l + 20.0
			gy = clampf(gy, G.band(gx, gy).x + 2, G.band(gx, gy).y - 2)
	elif not placed:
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
	if kind == "reel":
		# bobine de film (image Higgsfield) dans un halo ambré qui pulse, reflet qui passe de temps en temps
		var rs := 26.0
		var c := Vector2(0, -rs * 0.5 - 2 - gz + bob)
		draw_colored_polygon(PackedVector2Array([Vector2(-12, 0), Vector2(0, -3), Vector2(12, 0), Vector2(0, 3)]), Color(0, 0, 0, 0.4))
		draw_circle(c, 15.0 + sin(t * 0.12) * 1.5, Color(G.C_ECLAT, 0.22))
		var rt: Texture2D = _tex["reel"]
		draw_texture_rect(rt, Rect2(c - Vector2(rs, rs) * 0.5, Vector2(rs, rs)), false)
		if (t / 6) % 12 == 0:
			draw_line(c + Vector2(-7, -6), c + Vector2(-3, -6), Color(1, 1, 1, 0.9))
		return
	if kind == "outfit":
		# la tenue sur une vignette de pellicule qui flotte dans un halo ambré
		var oc := Vector2(0, -20.0 - gz + bob * 1.5)
		for i in 3:
			draw_circle(oc, 26.0 - i * 5.0 + sin(t * 0.1) * 1.5, Color(G.C_ECLAT, 0.13))
		var orr := Rect2(oc - Vector2(13, 13), Vector2(26, 26))
		draw_rect(orr.grow(2.5), Color("0b0816"))
		draw_texture_rect(_tex["outfit"], orr, false)
		draw_rect(orr.grow(1.0), G.C_ECLAT, false, 1.2)
		return
	var tex: Texture2D = _tex[kind]
	var sz := tex.get_size() / (8.0 if kind == "chicken" else 3.0)   # le burger (ex-poulet) est 8 fois plus fin (19 px de large)
	var top := Vector2(-sz.x / 2.0, -sz.y - gz - 1 + bob)
	if kind == "eclat":
		# cristal de Résonance : halo jaune orangé qui pulse (couleur de la cover), éclat blanc de temps en temps
		var c := top + sz * 0.5
		draw_circle(c, 7.0 + sin(t * 0.15), Color(1.0, 0.62, 0.18, 0.22 * a))
		draw_texture_rect(tex, Rect2(top, sz), false, Color(1, 1, 1, a))
		if (t / 6) % 5 == 0:
			draw_line(c + Vector2(-6, -5), c + Vector2(-3, -5), Color(1, 1, 1, a))
		return
	if kind == "bar":
		# barre de fer couchée au sol, plus grande que la nourriture (≈ 46 px), reflet qui passe
		var bs := tex.get_size() * (58.0 / tex.get_width())
		var bt := Vector2(-bs.x / 2.0, -bs.y - gz - 1 + bob)
		draw_colored_polygon(PackedVector2Array([Vector2(-30, 0), Vector2(0, -3), Vector2(30, 0), Vector2(0, 3)]), Color(0, 0, 0, 0.4))
		# halo ambré qui pulse : on la repère comme un objet à ramasser, pas comme un débris du décor
		var glow := 0.25 + 0.2 * sin(t * 0.12)
		for d in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1)]:
			draw_texture_rect(tex, Rect2(bt + d, bs), false, Color(1.0, 0.78, 0.35, glow * 1.6))
		draw_texture_rect(tex, Rect2(bt, bs), false)
		var sh := fmod(t * 0.9, 150.0) - 36.0
		if sh > -28.0 and sh < 28.0:
			draw_line(Vector2(sh - 2, bt.y + 1), Vector2(sh + 2, bt.y + bs.y - 1), Color(1, 0.95, 0.8, 0.7), 2.0)
		return
	draw_texture_rect(tex, Rect2(top, sz), false, Color(1, 1, 1, a))
