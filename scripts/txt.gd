class_name Txt
## TOUS LES TEXTES DU JEU passent ici : polices livrées avec le jeu (assets/fonts, licences libres),
## taille minimale lisible sur un petit écran, et traduction (assets/i18n/<langue>.json, clé = texte français).

const MIN_SIZE := 7            # 14 px en 1280×720 : lisible sur Steam Deck et sur un téléviseur

static var big := false        # option « Textes agrandis »
static var lang := "fr"
static var dict := {}
static var miss := {}          # banc --locmiss : textes affichés sans traduction
static var track := false
static var _made := {}         # textes déjà traduits (pour ne pas les compter comme oubliés)
static var _f := {}


# ------------------------------------------------------------------ polices
static func _font(n: String) -> Font:
	if not _f.has(n):
		var f: FontFile = load("res://assets/fonts/%s.ttf" % n)
		if n != "Symboles":
			f.fallbacks = [_font("Symboles")]      # ← → ↑ ↓ ✕ ○ □ △
		_f[n] = f
	return _f[n]


static func title() -> Font:
	return _font("Anton-Regular")


static func body() -> Font:
	return _font("Barlow-SemiBold")


static func bold() -> Font:
	return _font("Barlow-Bold")


static func heavy() -> Font:
	return _font("Barlow-ExtraBold")


static func mono() -> Font:
	return _font("ShareTechMono-Regular")


# ------------------------------------------------------------------ traduction
static func set_lang(l: String) -> void:
	lang = l
	dict = {}
	_made = {}
	if l != "fr":
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/i18n/%s.json" % l))
		if d is Dictionary:
			dict = d


## Texte dans la langue du joueur ; les phrases à trous se traduisent AVANT le % : Txt.t("%d vies") % n
static func t(s: String) -> String:
	if lang == "fr" or s == "":
		return s
	var r = dict.get(s)
	if r != null:
		if track:
			_made[r] = true
		return r
	return s


# ------------------------------------------------------------------ dessin
static func fs(size: int) -> int:
	if big and size < 14:
		return maxi(size + 1, MIN_SIZE + 1)
	return maxi(size, MIN_SIZE)


static func size(f: Font, s: String, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, sz := 16) -> Vector2:
	return f.get_string_size(t(s), al, w, fs(sz))


static func _place(f: Font, p: Vector2, s: String, al: int, w: float, sz: int) -> Array:
	# un texte plus large que sa case déborde de chaque côté au lieu d'être coupé
	if w > 0.0:
		var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 1.0
		if tw > w:
			if al == HORIZONTAL_ALIGNMENT_CENTER:
				p.x -= (tw - w) * 0.5
			elif al == HORIZONTAL_ALIGNMENT_RIGHT:
				p.x -= tw - w
			w = tw
	return [p, w]


static func draw(ci: CanvasItem, f: Font, p: Vector2, s: String, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, sz := 16, c := Color.WHITE) -> void:
	s = t(s)
	if track and s.length() > 1:
		_note(s)
	sz = fs(sz)
	var q := _place(f, p, s, al, w, sz)
	ci.draw_string(f, q[0], s, al, q[1], sz, c)


static func outline(ci: CanvasItem, f: Font, p: Vector2, s: String, al: int, w: float, sz: int, o: int, c: Color) -> void:
	s = t(s)
	sz = fs(sz)
	var q := _place(f, p, s, al, w, sz)
	ci.draw_string_outline(f, q[0], s, al, q[1], sz, o, c)


static func _note(s: String) -> void:
	if not _made.has(s) and not miss.has(s):
		miss[s] = true
		print("[loc] ", s.c_escape())
