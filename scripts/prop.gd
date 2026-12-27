class_name Prop
extends Fighter
## OBJET CASSABLE du décor (baril, caisse) : il encaisse quelques coups, vole en éclats
## et lâche parfois de la nourriture, à la Shredder's Revenge.

static var _tex: Dictionary = {}
var kind := "barrel"
var drop := ""
var tex: Texture2D
var broken := false
var wobble := 0
var pieces: Array = []      # chaque éclat : {p, v, r, vr, src}
var life := 0
var px := 1.0              # unités de jeu par pixel d'image (objets des Jardins : 3 fois plus fins)


func setup(k: String, d: String) -> void:
	kind = k
	drop = d
	team = 1
	add_to_group("props")
	if not _tex.has(k):
		_tex[k] = G.load_texture("res://assets/props/%s.png" % k)
	tex = _tex[k]
	if k.begins_with("jardins_") or k.begins_with("dore_") or k.begins_with("metro_") or k.begins_with("kairos_") or k.begins_with("coeur_"):
		px = 1.0 / 3.0
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	hp = 3 if k in ["barrel", "jardins_bust", "dore_bust", "dore_slot", "dore_clim", "dore_projo", "metro_distributeur", "metro_tourniquet", "metro_banc_tag", "metro_banc_sieges", "metro_banc_journal", "kairos_distributeur", "kairos_banc", "kairos_vitrine", "coeur_horloge", "coeur_popcorn", "coeur_etabli", "coeur_mannequin"] else 2
	hp_max = hp
	body_w = tex.get_width() * px + 6.0
	body_h = tex.get_height() * px


func take_hit(att: Fighter, m: Dictionary) -> void:
	hp -= 2 if (m.dmg >= 14 or m.launch_vz > 0) else 1
	hit_flash = 8
	hitstop = m.hitstop
	wobble = 10
	if hp > 0:
		Audio.cue("metal" if _metal() else "wood_hit", -2.0)     # fût en métal, caisse en bois
	if hp <= 0:
		_break(1 if gx >= att.gx else -1)


## Le bruit suit la matière : tôle et laiton d'un côté, bois, terre et verre de l'autre.
func _metal() -> bool:
	return kind in ["barrel", "dore_slot", "dore_clim", "dore_projo", "dore_rope", "dore_trolley"] or (kind.begins_with("kairos_") and not kind in ["kairos_vitrine", "kairos_jardiniere"]) or kind in ["coeur_bobines", "coeur_mannequin", "coeur_projecteur", "coeur_reverbere"] or (kind.begins_with("metro_") and not kind in ["metro_banc_tag", "metro_banc_journal"])


func _break(dir: int) -> void:
	broken = true
	remove_from_group("props")
	Audio.cue("metal_break" if _metal() else "wood_break", 0.0, 0.04)
	life = 60
	G.shake = maxf(G.shake, 2.5)
	G.game.fx_dust(gx, gy)
	G.game.fx_spark(gx, gy + 1, body_h * 0.5, true)
	# l'image est découpée en 3 x 3 éclats qui volent
	var w := tex.get_width() * px
	var h := tex.get_height() * px
	for j in 3:
		for i in 3:
			var src := Rect2(i * w / 3, j * h / 3, w / 3, h / 3)
			pieces.append({
				"p": Vector2(src.position.x + src.size.x / 2 - w / 2, src.position.y + src.size.y / 2 - h),
				"v": Vector2(dir * randf_range(0.5, 3.2) + (i - 1) * 0.8, -randf_range(2.0, 5.5) + j * 0.6),
				"r": 0.0, "vr": randf_range(-0.35, 0.35), "src": src})
	if drop != "":
		var pk := Pickup.new()
		pk.setup(drop, gx + dir * 6, gy)
		G.game.world.add_child(pk)


func _physics_process(_d: float) -> void:
	if hitstop > 0:
		hitstop -= 1
		sync_node()
		return
	hit_flash = maxi(0, hit_flash - 1)
	wobble = maxi(0, wobble - 1)
	if broken:
		life -= 1
		for pc in pieces:
			pc.v.y += 0.32
			pc.p += pc.v
			pc.r += pc.vr
			if pc.p.y > 0:
				pc.p.y = 0
				pc.v = Vector2(pc.v.x * 0.5, -pc.v.y * 0.3)
				pc.vr *= 0.5
		alpha = clampf(life / 20.0, 0, 1)
		if life <= 0:
			queue_free()
			return
	sync_node()


func _draw() -> void:
	var w := tex.get_width() * px
	var h := tex.get_height() * px
	if not broken:
		draw_shadow(w / 26.0)
		var sx := sin(wobble * 1.7) * wobble * 0.25
		draw_texture_rect(tex, Rect2(roundf(-w / 2 + sx), -h, w, h), false)
		if drop.begins_with("outfit:"):
			# une tenue est cachée dedans : un bref scintillement, toutes les deux secondes et demie
			var gt := Engine.get_physics_frames() % 150
			if gt < 24:
				var gk := sin(gt / 24.0 * PI)
				var gc := Vector2(w * 0.18, -h * 0.72)
				var gr := 7.0 * gk
				draw_circle(gc, gr * 0.8, Color(1.0, 0.8, 0.4, 0.25 * gk))
				draw_line(gc - Vector2(gr, 0), gc + Vector2(gr, 0), Color(1, 0.95, 0.8, gk), 1.0)
				draw_line(gc - Vector2(0, gr), gc + Vector2(0, gr), Color(1, 0.95, 0.8, gk), 1.0)
		return
	for pc in pieces:
		var src: Rect2 = pc.src
		draw_set_transform(pc.p.round(), pc.r, Vector2.ONE)
		draw_texture_rect_region(tex, Rect2(-src.size / 2, src.size), Rect2(src.position / px, src.size / px))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
