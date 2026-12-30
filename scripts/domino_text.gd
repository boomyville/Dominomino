extends RefCounted
## Fills a RichTextLabel with what a domino is: name, rarity, one line per effect (with its icon),
## the play condition and the statuses that are changing its damage.

const Icons = preload("res://scripts/icons.gd")
const Glossary = preload("res://scripts/glossary.gd")
const DescText = preload("res://scripts/desc_text.gd")
const PipFormula = preload("res://scripts/pip_formula.gd")
const GLOSSARY_FONT = preload("res://fonts/Nano.fnt")


## Set a RichTextLabel up the way every domino text uses it.
static func setup(rt: RichTextLabel) -> void:
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static var _token_re: RegEx = null


## Add one icon (a kind like "dmg" or a name like "fire") at the current position.
static func add_icon(rt: RichTextLabel, kind: String) -> void:
	rt.add_image(Icons.texture(kind), Icons.size_of(kind), Icons.size_of(kind))


## Append text in which :name: is replaced by that icon ("Gain 2 :fury:"; the pip dice are :die_3:). A :word: that is not
## an icon name stays as text.
static func append_rich(rt: RichTextLabel, text: String, keywords: bool = false) -> void:
	if _token_re == null:
		_token_re = RegEx.new()
		_token_re.compile(":([a-z0-9_]+):")
	var pos := 0
	for m in _token_re.search_all(text):
		if not Icons.exists(m.get_string(1)):
			continue
		rt.append_text(_kw(text.substr(pos, m.get_start() - pos), keywords))
		add_icon(rt, m.get_string(1))
		if keywords:
			note_icon(rt, m.get_string(1))
		pos = m.get_end()
	rt.append_text(_kw(text.substr(pos), keywords))


## keywords: a description, whose keywords (Fury, Shield ...) are coloured and get a card (see glossary.gd).
static func _kw(text: String, keywords: bool) -> String:
	return Glossary.highlight(text) if keywords else text


## An icon written inside a description (:fury:) names its keyword too: the card of the label asks for these (meta "icons").
static func note_icon(rt: RichTextLabel, name: String) -> void:
	var icons: Array = rt.get_meta("icons", [])
	if not icons.has(name):
		icons.append(name)
		rt.set_meta("icons", icons)


## Add a line: an icon, then text (the text may hold :name: icons too).
static func icon_line(rt: RichTextLabel, kind: String, text: String, tint: Color = Color.WHITE, changed: bool = false) -> void:
	add_icon(rt, kind)
	if changed:
		rt.push_color(tint)
	append_rich(rt, " " + text, true)
	if changed:
		rt.pop()
	rt.append_text("\n")


## What an upgrade (or downgrade) shown next to the old card is tinted with: green for a level up, red for a level down.
const UP_TINT := Color(0.45, 0.95, 0.45)
const ENHANCE_TINT := Color(0.35, 0.85, 1.0)      # a number Enhance raised
const DOWN_TINT := Color(1.0, 0.5, 0.45)


static func _rarity_line(d) -> String:
	var span: Vector2i = d.total_span()
	var level_text := ", level %d/%d" % [d.level(), d.max_level()] if d.max_level() > 1 else ""
	return "%s %s, pip total %s%s" % [d.data.rarity_name(), d.type(), str(span.x) if span.x == span.y else "%d-%d" % [span.x, span.y], level_text]


static func _cond_line(d, met: bool) -> String:
	var cond = d.data.condition
	if cond == null:
		return ""
	return "Only if %s%s." % [cond.text, "" if met else " (not met)"]


## The lines of a domino that a compared domino is checked against (so a changed line can be tinted).
static func _compare_lines(d) -> PackedStringArray:
	var out := PackedStringArray([_rarity_line(d), _cond_line(d, true)])
	return out


## A line of text, tinted when compare lines are given and this is not one of them.
static func _emit(rt: RichTextLabel, line: String, old: PackedStringArray, tint: Color, italic: bool = false) -> void:
	var changed := old.size() > 0 and not old.has(line)
	if changed:
		rt.push_color(tint)
	if italic:
		rt.push_italics()
	rt.append_text(Glossary.highlight(line))
	if italic:
		rt.pop()
	if changed:
		rt.pop()
	rt.append_text("\n")


## Which effects (by index) say something different on d than on the compared domino.
static func _changed_effects(game, d, compare) -> Dictionary:
	var out := {}
	var mine: Array = d.data.effects
	var theirs: Array = compare.data.effects
	for i in mine.size():
		if i >= theirs.size() or mine[i].shown_text(game, d) != theirs[i].shown_text(game, compare):
			out[i] = true
	return out


## index is the position in the hand (so "not met" can be shown), or -1 when the domino is not in hand.
## header false leaves out the name line (the info panel has its own title above the picture);
## panel true is the info panel's text: centred, and without the rarity / type / pip total / level line (the border
## colours say rarity and type, the name says the level, the picture says the pips).
static func fill(rt: RichTextLabel, game, d, index: int = -1, header: bool = true, panel: bool = false, compare = null,
		link_effects: bool = false) -> void:
	var def = d.data
	rt.clear()
	# compare: the same domino before a level change. Whatever is different on d is tinted (green up, red down).
	var old := PackedStringArray()
	var tint := UP_TINT
	var changed := {}
	var old_entries := []
	# a hand domino: its numbers include the Enhance it would get, and the lines that changes are tinted
	var boost: int = game.next_enhance() if game != null and index >= 0 and compare == null else 0
	var effect_script = load("res://scripts/effects/effect.gd")
	var keep_enhance: int = effect_script.enhance
	effect_script.enhance = 0
	if boost > 0:
		var plain_lines := []
		for e in def.effects:
			plain_lines.append(e.shown_text(game, d))
		for entry in PipFormula.entries(game, d):
			old_entries.append(entry.text)
		effect_script.enhance = boost
		tint = ENHANCE_TINT
		for i in def.effects.size():
			if def.effects[i].shown_text(game, d) != plain_lines[i]:
				changed[i] = true
	if compare != null:
		old = _compare_lines(compare)
		tint = UP_TINT if d.level() >= compare.level() else DOWN_TINT
		changed = _changed_effects(game, d, compare)
	if panel:
		rt.push_paragraph(HORIZONTAL_ALIGNMENT_CENTER)
	if header:
		rt.push_bold()
		rt.append_text("%s  [%s]" % [d.display_name(), d.pips_text()])
		rt.pop()
		rt.append_text("\n")
	if not panel:             # the panel has no such line: the border says the rarity, the name the level (+ / -)
		_emit(rt, _rarity_line(d), old, tint)
	if def.long != "":
		# the domino's own long text; an effect it does not name (an upgrade added it) still gets its line
		DescText.append_long(rt, game, d, def.long, changed, tint, link_effects)
		var named := DescText.used(def.long)
		for i in def.effects.size():
			if not named.has(i):
				if link_effects:
					rt.push_meta("fx:%d" % i)
				icon_line(rt, def.effects[i].icon(), def.effects[i].shown_text(game, d) + ".", tint, changed.has(i))
				if link_effects:
					rt.pop()
	else:
		if compare != null:
			for entry in PipFormula.entries(game, compare):
				old_entries.append(entry.text)
		var at := 0
		for entry in PipFormula.entries(game, d):
			if link_effects:
				rt.push_meta("fx:%d" % at)
			icon_line(rt, entry.k, entry.text + ".", tint, (compare != null or boost > 0) and not old_entries.has(entry.text))
			if link_effects:
				rt.pop()
			at += 1
	if def.condition != null:
		var met: bool = index < 0 or game.cond_ok(index)
		_emit(rt, _cond_line(d, met), old, UP_TINT if boost > 0 else tint, true)
	if panel:
		rt.pop()
	effect_script.enhance = keep_enhance



## The text of a relic. The names of the dominoes a weapon adds become links ("domino:Name:level") that the info panel
## answers with a popup of that domino's card (hover on a mouse, a click on a touch screen).
static func linked_text(relic) -> String:
	var out: String = relic.text
	if not relic.weapon:
		return out
	var names := []
	for a in relic.adds:
		if not names.has(a.t):
			names.append(a.t)
	names.sort_custom(func(x, y): return x.length() > y.length())     # longest first, so "Chop Chop" is found before "Chop"
	for i in names.size():
		out = out.replace(names[i], "{%d}" % i)
	for i in names.size():
		out = out.replace("{%d}" % i, "[url=domino:%s:%d][color=#8fd3ff][u]%s[/u][/color][/url]" % [names[i], relic.level, names[i]])
	return out


## Which dominoes the window of a clicked link shows: every kind of domino the weapon adds, the clicked one first. For anything
## that is not a weapon, only the clicked one.
static func link_names(relic, first: String) -> Array:
	var out := [first]
	if relic != null and relic.weapon:
		for a in relic.adds:
			if not out.has(a.t):
				out.append(a.t)
	return out


## The title of that window.
static func link_heading(relic) -> String:
	if relic != null and relic.weapon:
		return "%s adds" % relic.display_name()
	return ""


## A relic: its picture and name, rarity, then what it does.
static func fill_relic(rt: RichTextLabel, relic) -> void:
	rt.clear()
	rt.add_image(Icons.relic_texture(relic), Icons.RELIC_SIZE, Icons.RELIC_SIZE)
	rt.push_bold()
	rt.append_text("  " + relic.display_name())
	rt.pop()
	rt.append_text("\n%s %s\n" % [relic.rarity_name(), relic.kind_name()])
	append_rich(rt, linked_text(relic), true)
	if relic.weapon:
		rt.append_text("\n[i]%s[/i]" % relic.level_line())
	if relic.counter_text() != "":
		rt.append_text("\n[i]%s[/i]" % relic.counter_line())


## The glossary ids of the cards under a domino, as its info panel shows them: the keywords of its text, then what it is itself.
static func card_ids(game, d) -> Array:
	var rt := RichTextLabel.new()
	setup(rt)
	rt.set_meta("icons", [])
	fill(rt, game, d, -1, false, true, null)
	var ids: Array = Glossary.for_domino(d, Glossary.keywords(rt.get_parsed_text(), rt.get_meta("icons", [])))
	rt.free()
	return ids


## A glossary card, on as few lines as it can: "[icon] Name - what it does".
static func fill_status(rt: RichTextLabel, id: String, num: String = "") -> void:
	var e: Dictionary = Glossary.entry(id)
	rt.clear()
	rt.add_theme_font_override("normal_font", GLOSSARY_FONT)
	rt.add_theme_font_override("bold_font", GLOSSARY_FONT)
	add_icon(rt, e.icon)
	rt.push_bold()
	rt.push_color(Color(Glossary.KEYWORD_COLOR))
	rt.append_text(" " + e.name + ("" if num == "" else " (%s)" % num))
	rt.pop()
	rt.pop()
	rt.append_text(" - " + e.text)


## A relic as a list row: bold name, rarity, then what it does (the picture is drawn separately).
static func fill_relic_line(rt: RichTextLabel, relic) -> void:
	rt.clear()
	rt.push_bold()
	rt.append_text(relic.display_name())
	rt.pop()
	rt.append_text("  (%s %s)\n" % [relic.rarity_name(), relic.kind_name()])
	append_rich(rt, linked_text(relic), true)
	if relic.weapon:
		rt.append_text("\n[i]%s[/i]" % relic.level_line())
	if relic.counter_text() != "":
		rt.append_text("\n[i]%s[/i]" % relic.counter_line())
