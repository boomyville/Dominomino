extends RefCounted
## Icons for captions, info text, status tags and intents.
##
## Every icon has a NAME (lowercase, spaces become underscores: "Max Shield" -> "max_shield").
## To use your own art, drop a PNG called <name>.png in the matching folder under res://images/ (effect_icons,
## indicator_icons, element_icons or domino_pips: see folder_for()). A PNG in any of them is found by its name.
## If that file exists it is used; if not, the tiny built-in 8x8 pixel icon below is drawn instead.
## The full list of names is in images/effect_icons/README.md.
##
## Effects, statuses and intents ask for an icon by KIND ("dmg", "maxs", "impE" ...).
## NAME turns a kind into a name, and a name that is not in NAME is used as it is, so
## icon("fire") works too. Icons can also be written inside any text shown in a RichTextLabel as
## :name: (for example "Gain 2 :fury:"), see DominoText.append_rich().
##
## SIZE and RELIC_SIZE are the knobs for how big pictures are drawn (in game pixels). Custom PNGs of any
## size are scaled to fit, so paint helper icons at 16x16 (or 12x12 with SIZE = 12) and relics at 32x32.

const SIZE := 16
const RELIC_SIZE := 32
const DIE_SIZE := 13         # the pip dice in domino text (die_0 .. die_6, see pip_formula.gd)
const BITMAP := 8            # the built-in pictures are 8x8 and are scaled up to SIZE / RELIC_SIZE
const ROOT := "res://images/"
const EFFECT_DIR := ROOT + "effect_icons/"           # what a domino or status does: damage, shield, heal, draw ...
const INDICATOR_DIR := ROOT + "indicator_icons/"     # enemy intents and markers: attack, block, first, x ...
const ELEMENT_DIR := ROOT + "element_icons/"         # the element of a pip value: light, earth, water, fire, lightning, darkness
const PIP_DIR := ROOT + "domino_pips/"               # the pip dice in domino text: die_0 .. die_6 (+ _hi / _lo)
const ARTIFACT_DIR := ROOT + "artifact_icons/"       # one picture per artifact
const WEAPON_DIR := ROOT + "weapon_icons/"           # one picture per weapon
const ICON_DIRS := [EFFECT_DIR, INDICATOR_DIR, ELEMENT_DIR, PIP_DIR]     # searched in this order for a helper icon
const RELIC_DIRS := [ARTIFACT_DIR, WEAPON_DIR]                           # searched in this order for a relic picture
const INDICATORS := ["attack", "attack_life", "block", "mill", "first", "x", "unstable", "volatile", "ephemeral", "temporary"]
const ELEMENTS := ["light", "earth", "water", "fire", "lightning", "darkness"]

const SWORD := ["......##", ".....###", "....###.", ".#.###..", "..###...", "..##....", ".#.#....", "#......."]
const SHIELD := ["########", "########", "########", "########", ".######.", "..####..", "...##...", "........"]
const MAX_SHIELD := ["...##...", "..####..", ".######.", "########", "########", ".######.", "..####..", "...##..."]
const BROKEN_SHIELD := ["####.###", "###.####", "####.###", "#####.##", ".###.##.", "..#.##..", "...#....", "........"]
const CARD := [".######.", ".#....#.", ".#.##.#.", ".#.##.#.", ".#....#.", ".#....#.", ".######.", "........"]
const TRASH := ["..####..", "########", ".#.##.#.", ".#.##.#.", ".#.##.#.", ".#.##.#.", ".######.", "........"]
const LENS := ["..####..", ".##..##.", ".#....#.", ".#....#.", ".##..##.", "..####..", "......#.", ".......#"]
const POWER := ["...##...", "..####..", ".##..##.", "........", "...##...", "..####..", ".##..##.", "........"]
const ARROWHEAD := ["...##...", "..####..", ".######.", "########", "...##...", "...##...", "..####..", ".##..##."]
const BOLT := ["....###.", "...###..", "..###...", ".######.", "...###..", "..##....", ".##.....", "#......."]
const HEART := [".##..##.", "########", "########", "########", ".######.", "..####..", "...##...", "........"]
const DIE := ["########", "#......#", "#.#..#.#", "#......#", "#......#", "#.#..#.#", "#......#", "########"]
const FLAME := ["...#....", "..##..#.", "..###.#.", ".#######", ".#######", ".#######", "..#####.", "...###.."]
const DOWN := ["........", "##....##", ".##..##.", "..####..", "...##...", "........", "########", "........"]
const DROP := ["...##...", "...##...", "..####..", "..####..", ".######.", ".######.", ".######.", "..####.."]
const PLUS := ["...##...", "...##...", "...##...", "########", "########", "...##...", "...##...", "...##..."]
const HEART_LINE := [".##..##.", "#..##..#", "#......#", "#......#", ".#....#.", "..#..#..", "...##...", "........"]
const CRACKED := [".##..##.", "##.##.##", "###..###", "##.##.##", ".##..##.", "..#.##..", "...#....", "........"]
const ENERGY := ["..####..", "########", "#......#", "#.####.#", "#.####.#", "#......#", "########", "........"]
const SUN := ["#..##..#", ".#.##.#.", "..####..", "########", "########", "..####..", ".#.##.#.", "#..##..#"]
const MOUNTAIN := ["........", "...##...", "..####..", "..####.#", ".######.", ".#######", "########", "........"]
const MOON := ["..####..", ".###....", "####....", "####....", "####....", ".###....", "..####..", "........"]
const GEM := ["........", "...##...", "..####..", ".######.", "..####..", "...##...", "........", "........"]
const GEM_OUTLINE := ["........", "...##...", "..#..#..", ".#....#.", "..#..#..", "...##...", "........", "........"]
const STOP := [".######.", "########", "########", "########", "########", "########", "########", ".######."]
const UP := ["...##...", "..####..", ".######.", "########", "...##...", "...##...", "...##...", "........"]
const FIRST := ["...##...", "..###...", ".####...", "...##...", "...##...", "...##...", ".######.", "........"]
const GEM_RARE := ["...##...", "..####..", ".######.", "########", ".######.", "..####..", "...##...", "........"]

## icon name -> built-in bitmap (used when there is no PNG for that name)
const PIXEL := {
	"damage": SWORD, "multi_hit": SWORD, "shield": SHIELD, "max_shield": MAX_SHIELD, "break_shield": BROKEN_SHIELD, "draw": CARD,
	"discard_random": TRASH, "discard": TRASH, "tutor": LENS, "power": POWER, "boost": BOLT, "sharp": ARROWHEAD, "heal": HEART,
	"reroll_all": DIE, "reroll": DIE, "fury": FLAME, "impair": DOWN, "self_damage": DROP, "generate": PLUS,
	"life": HEART_LINE, "lose_life": CRACKED, "energy": ENERGY, "uptick": UP, "end_turn": STOP, "first": FIRST,
	# what a domino is (the glossary cards under it)
	"unstable": DIE, "volatile": BOLT, "ephemeral": FLAME, "temporary": CRACKED,
	# enemy intents
	"attack": SWORD, "attack_life": SWORD, "block": SHIELD, "mill": CARD, "garbage": TRASH,
	# pip elements
	"light": SUN, "earth": MOUNTAIN, "water": DROP, "fire": FLAME, "lightning": BOLT, "darkness": MOON,
}

## kind (the id used by effects, statuses and intents) -> icon name. A kind that is missing here
## simply uses its own id as the name.
const NAME := {
	"dmg": "damage", "hit": "multi_hit", "shield": "shield", "maxs": "max_shield", "draw": "draw",
	"discR": "discard_random", "discP": "discard", "tutor": "tutor", "power": "power", "boost": "boost", "arrow": "sharp",
	"heal": "heal", "rerollA": "reroll_all", "rerollP": "reroll", "fury": "fury", "impS": "impair",
	"impE": "impair", "selfdmg": "self_damage", "gen": "generate", "life": "life", "paylife": "lose_life",
	"atk": "attack", "lifeatk": "attack_life", "blk": "block", "discH": "discard", "junk": "garbage",
	"drawattack": "draw", "drawUntil": "draw", "lookPick": "draw", "gain": "energy",
}

static var _cache := {}
static var _custom := {}


## "Max Shield" -> "max_shield", "Veteran's Edge" -> "veterans_edge".
static func slug(s: String) -> String:
	var out := ""
	for ch in s.to_lower().replace(" ", "_"):
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
			out += ch
	return out


## The icon name for a kind (or for a name, which stays as it is).
static func name_of(kind: String) -> String:
	return slug(NAME.get(kind, kind))


## The folder a helper icon belongs in (where tools/export_icon_templates.gd writes it).
static func folder_for(icon_name: String) -> String:
	if icon_name.begins_with("die_"):
		return PIP_DIR
	if icon_name in ELEMENTS:
		return ELEMENT_DIR
	if icon_name in INDICATORS:
		return INDICATOR_DIR
	return EFFECT_DIR


## Every icon name the game knows about (the files <name>.png in the icon folders can replace).
static func all_names() -> Array:
	var out := PIXEL.keys()
	out.append("x")           # the red X shown on a domino that cannot be played
	out.sort()
	return out


## Forget which PNGs were found (call after adding files while the game is running).
static func clear_cache() -> void:
	_cache.clear()
	_custom.clear()


## The helper icon PNG for this name (from any of the helper icon folders), or null when there is none. A picture of an
## artifact or weapon can be used as an icon too (the Thorns card wears war_gloves), so those folders are searched last.
static func custom_texture(icon_name: String) -> Texture2D:
	for dir in ICON_DIRS + RELIC_DIRS:
		var tex := _png(dir + icon_name + ".png")
		if tex != null:
			return tex
	return null


## The artifact / weapon PNG for this relic name: images/artifact_icons first, then images/weapon_icons.
static func relic_png(icon_name: String) -> Texture2D:
	for dir in RELIC_DIRS:
		var tex := _png(dir + icon_name + ".png")
		if tex != null:
			return tex
	return null


static func _png(path: String) -> Texture2D:
	if _custom.has(path):
		return _custom[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Texture2D:
			tex = res
	elif FileAccess.file_exists(path):
		# not imported yet (running from the project folder): read the file directly
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_custom[path] = tex
	return tex


## How big an icon is drawn in text: the pip dice are smaller than the rest.
static func size_of(kind: String) -> int:
	return DIE_SIZE if name_of(kind).begins_with("die_") else SIZE


## Is there any icon (PNG or built-in) for this kind or name?
static func exists(kind: String) -> bool:
	if kind == "x":
		return true
	var n := name_of(kind)
	return PIXEL.has(n) or custom_texture(n) != null


## The icon as a texture for Controls and RichTextLabel. A PNG wins over the built-in 8x8 icon
## (the built-in one is black unless color says otherwise). Kind "x" is the red X.
static func texture(kind: String, color: Color = Color.BLACK) -> Texture2D:
	var n := name_of(kind)
	var tex := custom_texture(n)       # images/indicator_icons/x.png replaces the red X too
	if tex != null:
		return tex
	if kind == "x":
		return _pixel_texture("x", [], color)
	return _pixel_texture(n, PIXEL.get(n, []), color)


static func _pixel_texture(key_name: String, rows: Array, color: Color, px: int = SIZE) -> Texture2D:
	var key := "%s%s%d" % [key_name, color.to_html(), px]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(BITMAP, BITMAP, false, Image.FORMAT_RGBA8)
	if key_name == "x":
		var red := Color(0.85, 0.0, 0.0)
		for i in range(1, 7):
			for t in [0, 1]:
				img.set_pixel(i, mini(i + t, 7), red)
				img.set_pixel(7 - i, mini(i + t, 7), red)
	else:
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				if row[x] == "#":
					img.set_pixel(x, y, color)
	if px != BITMAP:
		img.resize(px, px, Image.INTERPOLATE_NEAREST)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## A relic's picture: images/artifact_icons/<relic name>.png or images/weapon_icons/<weapon name>.png (RELIC_SIZE), or a little gem whose shape shows its rarity.
static func relic_texture(relic) -> Texture2D:
	var tex := relic_png(slug(relic.title))
	if tex != null:
		return _fit_relic(tex, slug(relic.title))
	var rows: Array = GEM_OUTLINE
	if relic.weapon:
		return _pixel_texture("weapon", SWORD, Color.BLACK, RELIC_SIZE)
	if relic.rarity == "u":
		rows = GEM
	elif relic.rarity == "r":
		rows = GEM_RARE
	return _pixel_texture("gem_" + relic.rarity, rows, Color.BLACK, RELIC_SIZE)


## A picture that does not divide RELIC_SIZE evenly (24 into 32 is 1.33x) is stretched unevenly by the game: every
## third pixel comes out double wide. So it is enlarged by a whole number (1x for 24) and centred on a RELIC_SIZE
## square instead. 8, 16 and 32 pixel pictures already fit (4x, 2x, 1x) and are returned as they are.
static func _fit_relic(tex: Texture2D, key: String) -> Texture2D:
	var w := tex.get_width()
	var h := tex.get_height()
	if w == h and RELIC_SIZE % w == 0:
		return tex
	if w > RELIC_SIZE or h > RELIC_SIZE:
		return tex
	var ck := "fit:" + key
	if _custom.has(ck):
		return _custom[ck]
	var k := maxi(1, RELIC_SIZE / maxi(w, h))
	var src := tex.get_image()
	src.convert(Image.FORMAT_RGBA8)
	if k > 1:
		src.resize(w * k, h * k, Image.INTERPOLATE_NEAREST)
	var canvas := Image.create(RELIC_SIZE, RELIC_SIZE, false, Image.FORMAT_RGBA8)
	canvas.blit_rect(src, Rect2i(0, 0, src.get_width(), src.get_height()),
			Vector2i((RELIC_SIZE - src.get_width()) / 2, (RELIC_SIZE - src.get_height()) / 2))
	var out := ImageTexture.create_from_image(canvas)
	_custom[ck] = out
	return out


## Draw the icon for a kind at pos (top-left), SIZE x SIZE.
static func draw(ci: CanvasItem, kind: String, pos: Vector2, color: Color = Color.BLACK) -> void:
	ci.draw_texture_rect(texture(kind, color), Rect2(pos, Vector2(SIZE, SIZE)), false)
