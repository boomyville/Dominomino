extends RefCounted
## THE DOMINO CATALOGUE is data/dominoes.json: a list of readable rows. How to write one: docs/dominoes.md, or use the
## in-game editor ("Create a domino (dev)"), which writes the file for you when the game runs from the Godot editor.
## Saved games remember dominoes by their position in the list, so only ever add at the END.

## Index of Garbage: always at this position (saved games remember dominoes by position, so new dominoes go after it).
const GARBAGE := 93

const DominoData = preload("res://scripts/domino_data.gd")
const PipSpec = preload("res://scripts/pip_spec.gd")
const EffectFactory = preload("res://scripts/effects/effect_factory.gd")
const ConditionFactory = preload("res://scripts/conditions/condition_factory.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const Characters = preload("res://scripts/characters.gd")

## The readable rows of data/dominoes.json, in order. (Declared before TY, which is made from it.)
static var CATALOGUE: Array = DominoSchema.load_rows()

## The catalogue as the engine reads it: short keys (n, r, c, p, fx...), made from CATALOGUE by domino_schema.gd.
static var TY: Array = DominoSchema.convert_all(CATALOGUE)


## The automatic complexity of each row (every level of a domino has the same one).
static var AUTO_COMPLEXITY: Array = CATALOGUE.map(func(r): return DominoSchema.complexity(r))


## Build the catalogue: one DominoData per row of TY (the Garbage entry is the last).
static func build() -> Array:
	var out := []
	for i in TY.size():
		out.append(make_data(i, TY[i]))
	return out


## One DominoData from a row. upgrades.gd uses it for the other levels of a domino (the row is a changed copy).
static func make_data(i: int, row: Dictionary):
	var d = DominoData.new()
	d.id = i
	d.row = row
	d.title = row.n
	d.rarity = row.r
	d.tier = row.get("tier", row.r)
	d.complexity = int(row["cx"]) if row.has("cx") else (AUTO_COMPLEXITY[i] if i < AUTO_COMPLEXITY.size() else 1)
	d.top = row.get("top", false)
	d.bottom = row.get("bot", false)
	d.short = row.get("s", "")
	d.long = row.get("d", "")
	d.condition = ConditionFactory.make(row.c)
	d.ephemeral = row.get("e", false)
	d.retired = row.get("ret", false)
	var p: Array = row.get("p", [0, 0])
	d.pips = [PipSpec.parse(p[0]), PipSpec.parse(p[1])]
	for e in row.fx:
		d.effects.append(EffectFactory.make(e))
	if row.has("cat"):                      # the categories say it: only a domino that is "contact" triggers Thorns
		d.categories = row.cat.duplicate()
		d.contact = d.categories.has("contact")
	else:                                   # a row without categories: an attack is contact unless "contact": false
		d.contact = row.get("ct", true)
	# every attack is exactly one of contact / non-contact, and a skill is neither
	d.categories.erase("non-contact")
	d.categories.erase("contact")
	if d.has_attack():
		d.categories.push_front("contact" if d.contact else "non-contact")
	return d


## Does a list of categories hold this one, itself or as one of its sub-categories? A sword domino is a melee domino.
static func in_category(categories: Array, c: String) -> bool:
	return categories.has(c) or DominoSchema.SUB_CATEGORIES.get(c, []).any(func(s): return categories.has(s))


## Can a domino with these categories be handed out? source: "reward", "shop", "event", or "battle" (made during a fight,
## only for that fight). owned: the character's categories. The groups are explained at CATEGORIES in domino_schema.gd.
static func can_offer(categories: Array, owned: Array, source: String = "reward") -> bool:
	if categories.has("starter") and source != "battle":
		return false
	if categories.has("event") and source != "event":
		return false
	for c in DominoSchema.CLASS_CATEGORIES + DominoSchema.GEAR_CATEGORIES:
		if categories.has(c) and not in_category(owned, c):
			return false
	var themes := categories.filter(func(c): return DominoSchema.THEME_CATEGORIES.has(c))
	return themes.is_empty() or themes.any(func(c): return in_category(owned, c))


## A random kind of domino (never Garbage or a weapon domino): 60% common, 30% uncommon, 10% rare.
## Pass the game's RandomNumberGenerator to make it repeatable from the seed.
## exclude: kinds (ids) not to pick, so a shop or a reward screen does not offer the same domino twice.
## owned, source: see can_offer.
static func rand_type(rng: RandomNumberGenerator = null, exclude: Array = [], owned: Array = Characters.DEFAULT_CATEGORIES,
		source: String = "reward") -> int:
	var x: float = rng.randf() if rng != null else randf()
	var r := "c" if x < 0.6 else ("u" if x < 0.9 else "r")
	return rand_type_of(r, rng, exclude, owned, source)


## A random kind of this rarity.
static func rand_type_of(r: String, rng: RandomNumberGenerator = null, exclude: Array = [],
		owned: Array = Characters.DEFAULT_CATEGORIES, source: String = "reward") -> int:
	var all := []
	for i in TY.size():
		if TY[i].r == r and not TY[i].get("ret", false) and can_offer(TY[i].get("cat", []), owned, source):
			all.append(i)
	var pool := all.filter(func(i): return not exclude.has(i))
	if pool.is_empty():       # everything of this rarity is excluded: allow repeats rather than fail
		pool = all
	var k: int = rng.randi() if rng != null else randi()
	return pool[k % pool.size()]


## Is there a domino with this name? (index_of answers -1 for none: take care not to use that as an index.)
static func has_name(title: String) -> bool:
	return index_of(title) >= 0


## Position of a kind in the catalogue by its name (-1 if there is none).
static func index_of(title: String) -> int:
	for i in TY.size():
		if TY[i].n == title:
			return i
	return -1
