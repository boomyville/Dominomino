extends RefCounted
const DominoSchema = preload("res://scripts/domino_schema.gd")
## What each status (and shield, lives) means, for the "status effect information" cards that can be
## shown under a domino's info. Add an entry here and map the effect kinds that use it in BY_KIND.

const ENTRIES := {
	"fury": {"name": "Fury", "icon": "fury",
		"text": "Adds its value to attack damage. Decays per attack played"},
	"impair": {"name": "Impair", "icon": "impair",
		"text": "Subtracts its value from attack damage. Decays per attack played"},
	"power": {"name": "Power", "icon": "power",
		"text": "Adds its value to attack damage. Lasts the whole battle"},
	"boost": {"name": "Boost", "icon": "boost",
		"text": "Adds its value to the next attack only"},
	"sharp": {"name": "Sharp", "icon": "sharp", "exact": true,
		"text": "An arrow's Sharp is added to the damage of the shoot domino that uses it"},
	"berserk": {"name": "Berserk", "icon": "fury",
		"text": "User can only play attacks. Decays per turn"},
	"stalwart": {"name": "Stalwart", "icon": "shield",
		"text": "Doubles shield gained. Decays per turn"},
	"regenerative": {"name": "Regenerative", "icon": "heal",
		"text": "Doubles healing. Decays per turn"},
	"enfeeble": {"name": "Enfeeble", "icon": "shield",
		"text": "Shield gained is halved (rounded up). Decays per turn"},
	"vulnerable": {"name": "Vulnerable", "icon": "damage",
		"text": "Takes 50% more damage from attacks (rounded up). Decays per turn"},
	"thorns": {"name": "Thorns", "icon": "war_gloves",
		"text": "Attackers take this much damage for each contact attack. Lasts the whole battle"},
	"regen": {"name": "Regen", "icon": "heal",
		"text": "Heal at the start of the turn. Decays by 1 after healing"},
	"invincibility": {"name": "Invincibility", "icon": "shield",
		"text": "The next hit does no damage. Each hit uses up 1"},
	"haste": {"name": "Haste", "icon": "draw",
		"text": "Draw extra dominoes each turn. Lasts the whole battle"},
	"encumbered": {"name": "Encumbered", "icon": "draw",
		"text": "Draw fewer dominoes each turn. Lasts the whole battle"},
	"stun": {"name": "Stun", "icon": "end_turn",
		"text": "Skips its next action. On you: no dominoes this turn. Decays per turn"},
	"echo": {"name": "Echo", "icon": "reroll",
		"text": "The next domino played is played twice. Each domino played uses up 1"},
	"burn": {"name": "Burn", "icon": "fire",
		"text": "Take damage (blockable) when attacking. Decays per trigger and per turn"},
	"poison": {"name": "Poison", "icon": "darkness",
		"text": "Lose HP (unblockable) at the end of the turn. Decays per turn"},
	"paralysis": {"name": "Paralysis", "icon": "energy",
		"text": "Gain less energy at the start of the turn. Decays per turn"},
	"frozen": {"name": "Frozen", "icon": "water",
		"text": "Cannot rotate dominoes. Decays per turn"},
	"enhance": {"name": "Enhance", "icon": "uptick",
		"text": "The next domino played has all its numbers increased. Used up when a domino is played"},
	"vigour": {"name": "Vigour", "icon": "energy",
		"text": "Gain extra energy at the start of the turn. Decays per turn"},
	"chaotic": {"name": "Chaotic", "icon": "volatile",
		"text": "Drawn dominoes become volatile. Lasts the whole battle"},
	"equalisation": {"name": "Equalisation", "icon": "energy",
		"text": "Every domino costs 3 energy to play, whatever it touches. Pips must still match. Lasts the whole battle"},
	"induction": {"name": "Induction", "icon": "lightning",
		"text": "Gain this much energy for every attack domino you play. Lasts the whole battle"},
	"endurance": {"name": "Endurance", "icon": "life",
		"text": "When your HP or lives run out, use up 1 charge to be left with 1 HP or gain 1 life instead"},
	"shield": {"name": "Shield", "icon": "shield",
		"text": "Damage is dealt to shields before health. Excess over Max Shield is lost at start of the turn"},
	"max_shield": {"name": "Max Shield", "icon": "max_shield",
		"text": "Most shield kept at the start of the turn (9 to start with)"},
	"life": {"name": "Lives", "icon": "life", "words": ["Lives", "Life"],
		"text": "When lives reach 0, the user is defeated"},
	# what a domino itself is (not an effect it has)
	"unstable": {"name": "Unstable", "icon": "unstable",
		"text": "Randomise pip value at the start of battle"},
	"volatile": {"name": "Volatile", "icon": "volatile",
		"text": "Randomise pip value at the start of the turn"},
	"burned": {"name": "Burned", "icon": "fire",
		"text": "Costs HP to play (shield blocks it). Dominoes played next to it cost its number in HP and catch it. Decays per turn"},
	"electrified": {"name": "Electrified", "icon": "lightning",
		"text": "Costs extra energy to play. Dominoes played next to it lose its number in energy afterwards. Decays per turn"},
	"frostbite": {"name": "Frostbite", "icon": "water",
		"text": "Can only touch 1 other domino when played, and no domino can be played next to it. Decays per turn, also on the board"},
	"petrified": {"name": "Petrified", "icon": "earth",
		"text": "Cannot be played. Decays per turn"},
	"ephemeral": {"name": "Ephemeral", "icon": "ephemeral",
		"text": "Discarded at the end of the turn"},
	"temporary": {"name": "Temporary", "icon": "temporary",
		"text": "Removed permanently when the battle ends"},
	"doubled": {"name": "Double Damage", "icon": "damage", "exact": true,
		"text": "Your next attack deals double damage. Each attack you make uses up 1 stack"},
	"fortitude": {"name": "Fortitude", "icon": "shield",
		"text": "Every time you gain shield it is higher by the Fortitude. Lasts the whole battle"},
	# categories (domino_schema.gd CATEGORIES)
	"contact": {"name": "Contact", "icon": "damage",
		"text": "An attack that touches its target. Thorns hurt the attacker"},
	"non-contact": {"name": "Non-contact", "icon": "damage",
		"text": "An attack from a distance. Thorns do not hurt the attacker"},
	"melee": {"name": "Melee", "icon": "damage",
		"text": "A close combat domino"},
	"tmp_pips": {"name": "Changed this battle", "icon": "uptick",
		"text": "Its pips were changed for this battle only (shown in orange). They go back when the battle ends"},
	"tmp_level": {"name": "Upgraded this battle", "icon": "uptick",
		"text": "Its level was raised for this battle only (the mark is orange). It goes back when the battle ends"},
	# enhancements: what an event did to this one domino for good ("uptick:N" is made by entry())
	"pin_top": {"name": "Top of the stack", "icon": "uptick",
		"text": "Starts every battle on top of the draw pile: drawn first"},
	"pin_bottom": {"name": "Bottom of the stack", "icon": "impair",
		"text": "Starts every battle at the bottom of the draw pile: drawn last"},
}

## What a domino itself is. These cards always show under a domino: the explanation used to be a line of its text, and a
## player needs it. The statuses (Fury, Power ...) show only with the "status effect information" setting.
const PROPERTIES := ["burned", "electrified", "frostbite", "petrified", "unstable", "volatile", "ephemeral", "temporary"]
## Categories and the enhancements of this one domino (uptick, top or bottom of the stack) show under it too, always.
const CATEGORY_IDS := ["contact", "non-contact", "melee"]


## The entry for a glossary id ("uptick:2" is made here: its amount is the domino's own).
static func entry(id: String) -> Dictionary:
	if id.begins_with("uptick:"):
		var n := int(id.substr(7))
		return {"name": "Uptick +%d" % n, "icon": "uptick", "text": "Every pip was raised by %d for good (permanent, shown in green; never past 6)" % n}
	return ENTRIES[id]


## Does this card always show (without the "status effect information" setting)?
static func always(id: String) -> bool:
	return PROPERTIES.has(id) or CATEGORY_IDS.has(id) or id.begins_with("uptick:") or id.begins_with("pin_") or id.begins_with("tmp_")

## Colour of a keyword in a description (and of the name on its card).
const KEYWORD_COLOR := "#ffd36b"

static var _words := {}                  # lower case word -> glossary id
static var _res: Array = []              # the patterns: one for the words in any case, one for "exact" entries (this case only)


## The words a glossary entry is found by: its name, or "words" of its entry when that is not enough. An entry with "exact": true
## is only found when written exactly like its name (Double Damage, not the "double damage" of an ordinary sentence).
static func _build() -> void:
	_words.clear()
	var lists := {"": [], "exact": []}
	for id in ENTRIES:
		if id.begins_with("pin_"):
			continue
		for w in ENTRIES[id].get("words", [ENTRIES[id].name]):
			_words[str(w).to_lower()] = id
			lists["exact" if ENTRIES[id].get("exact", false) else ""].append(str(w))
	_res.clear()
	for mode in ["", "exact"]:
		var keys: Array = lists[mode]
		if keys.is_empty():
			continue
		keys.sort_custom(func(a, b): return a.length() > b.length())      # "Max Shield" before "Shield"
		var parts := PackedStringArray()
		for k in keys:
			parts.append(str(k).replace(" ", "\\s+"))
		var re := RegEx.new()
		re.compile(("" if mode == "exact" else "(?i)") + "\\b(?:" + "|".join(parts) + ")s?\\b")
		_res.append(re)


## The glossary ids named in a description, in the order they come: by their word ("Fury", "max shield") or by an icon written
## inside the text (:fury:, :shield:). So a new status shows its card as soon as a text names it.
static func keywords(text: String, icons: Array = []) -> Array:
	if _res.is_empty():
		_build()
	text = _plain(text)
	var found := []                                  # [position, id]
	for re in _res:
		for m in re.search_all(text):
			var w := " ".join(m.get_string().to_lower().split(" ", false))
			w = w.substr(0, w.length() - 1) if not _words.has(w) and w.ends_with("s") else w
			if _words.has(w) and not found.any(func(f): return f[1] == _words[w]):
				found.append([m.get_start(), _words[w]])
	found.sort_custom(func(a, b): return a[0] < b[0])
	var out := []
	for f in found:
		out.append(f[1])
	for icon in icons:                               # (an icon has no place in the text: after the words)
		if ENTRIES.has(icon) and not out.has(icon) and not icon.begins_with("pin_"):
			out.append(icon)
	return out


## The text of an artifact as words: what is inside a link (the names of dominoes) goes, "max :shield:" is "max shield" and an icon
## that is a glossary entry (:fury:) is its name.
static func _plain(text: String) -> String:
	var link := RegEx.new()
	link.compile("\\[url[^\\]]*\\].*?\\[/url\\]")
	text = link.sub(text, " ", true)
	text = text.replace("max :shield:", "max shield").replace("Max :shield:", "Max shield")
	var token := RegEx.new()
	token.compile(":([a-z0-9_]+):")
	for m in token.search_all(text):
		var id := m.get_string(1)
		if ENTRIES.has(id):
			text = text.replace(m.get_string(), ENTRIES[id].name)
	return text


## A description with its keywords in KEYWORD_COLOR. The text may hold BBCode: tags and the text of a link are left alone.
static func highlight(text: String) -> String:
	if _res.is_empty():
		_build()
	var out := ""
	var pos := 0
	var link := 0
	var tag := RegEx.new()
	tag.compile("\\[[^\\]]*\\]")
	for m in tag.search_all(text):
		out += _paint(text.substr(pos, m.get_start() - pos)) if link == 0 else text.substr(pos, m.get_start() - pos)
		var t := m.get_string()
		if t.begins_with("[url"):
			link += 1
		elif t == "[/url]":
			link = maxi(0, link - 1)
		out += t
		pos = m.get_end()
	out += _paint(text.substr(pos)) if link == 0 else text.substr(pos)
	return out


static func _paint(seg: String) -> String:
	for re in _res:
		seg = re.sub(seg, "[color=%s]$0[/color]" % KEYWORD_COLOR, true)
	return seg


## The glossary ids of an artifact or weapon, from the words of its text (see keywords).
static func for_relic(_r, kw: Array = []) -> Array:
	return kw.duplicate()


## The glossary ids (in order, no repeats) for a domino: the keywords of its description (kw), then what the domino itself is.
static func for_domino(d, kw: Array = []) -> Array:
	var out := kw.duplicate()
	if d.mark != "":
		out.append(d.mark)
	for c in _with_parents(d.data.categories):   # what kind of domino it is
		if ENTRIES.has(c) and not out.has(c):
			out.append(c)
	if d.uptick_total > 0:                       # what events did to this one domino
		out.append("uptick:%d" % d.uptick_total)
	if d.pin != "":
		out.append("pin_" + d.pin)
	elif d.data.top:                             # (a kind that starts there by itself: Quick Draw++, Mulligan)
		out.append("pin_top")
	elif d.data.bottom:
		out.append("pin_bottom")
	if d.tmp[0] or d.tmp[1]:
		out.append("tmp_pips")
	if d.level_kind() == "t":
		out.append("tmp_level")
	var volatile := false
	var unstable := false
	for spec in d.specs:
		if spec.is_volatile():
			volatile = true
		elif spec.ranged():
			unstable = true
	if unstable:
		out.append("unstable")
	if volatile:
		out.append("volatile")
	if d.data.ephemeral or d.extra_ephemeral:
		out.append("ephemeral")
	if d.origin == "equipment" or d.origin == "created":
		out.append("temporary")
	return out


## The categories and the ones they are part of (a sword domino shows the Melee card too).
static func _with_parents(categories: Array) -> Array:
	var out := categories.duplicate()
	for parent in DominoSchema.SUB_CATEGORIES:
		if not out.has(parent) and DominoSchema.SUB_CATEGORIES[parent].any(func(c): return out.has(c)):
			out.append(parent)
	return out
