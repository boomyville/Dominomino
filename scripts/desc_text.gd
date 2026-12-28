extends RefCounted
## Short and long domino descriptions, written as templates in the catalogue (dominoes.json):
##   "s"  SHORT: the icons and numbers drawn under a domino in your hand      "{0}{damage}"
##   "d"  LONG:  the text in the domino info (a few lines, \n starts a new one)  "Deal {0} damage."
## A template is plain text with these tokens:
##   {name}  a helper icon: {damage} {shield} {heal} {fire} {first} ...  (see images/effect_icons/README.md)
##   {0}     the number of effect 0 (the first one in "fx"), worked out for the board right now:
##           damage already includes Fury, Power, Boost and Impair, and it is a range ("3-11") while pips are unrolled
##   {v0}    the base number of effect 0 before those: damage per hit, per pip ...
## Every effect should be named by its number, even one that shows no number ({1}{reroll_all} shows only the icon).
## An effect the template never mentions (an upgrade can add one) is added automatically, so nothing is hidden.
## A level can have its own text: "levels": {"2": {"s": "...", "d": "..."}}.
## With no "s" the short text is every effect as {i}{icon}, plus the marker icon of the play condition.
## A MARKER icon (first) says how a domino can be played. It stays when the domino cannot be played,
## while the effect icons and numbers turn into one red X.

const Glossary = preload("res://scripts/glossary.gd")
const Icons = preload("res://scripts/icons.gd")
const PipFormula = preload("res://scripts/pip_formula.gd")

## play condition id -> marker icon shown in the short text
const MARKER := {"n:tPlay:le:0": "first"}     # played_0_or_fewer_this_turn: the first play

static var _re: RegEx = null
static var _now_re: RegEx = null
static var _cache := {}


## The template as a list: {t: "text", s}, {t: "icon", s}, {t: "num", i} or {t: "val", i}.
static func tokens(template: String) -> Array:
	if _cache.has(template):
		return _cache[template]
	if _re == null:
		_re = RegEx.new()
		_re.compile("\\{(v?\\d+|[A-Za-z_]+)\\}")
	var out := []
	var pos := 0
	for m in _re.search_all(template):
		if m.get_start() > pos:
			out.append({"t": "text", "s": template.substr(pos, m.get_start() - pos)})
		var body := m.get_string(1)
		if body.is_valid_int():
			out.append({"t": "num", "i": int(body)})
		elif body.begins_with("v") and body.substr(1).is_valid_int():
			out.append({"t": "val", "i": int(body.substr(1))})
		else:
			out.append({"t": "icon", "s": body})
		pos = m.get_end()
	if pos < template.length():
		out.append({"t": "text", "s": template.substr(pos)})
	_cache[template] = out
	return out


## Which effects (by index) the template names.
static func used(template: String) -> Array:
	var out := []
	for t in tokens(template):
		if (t.t == "num" or t.t == "val") and not out.has(t.i):
			out.append(t.i)
	return out


## The short text of a kind of domino (its own, or every effect as {i}{icon} plus the condition marker).
static func short_template(data) -> String:
	if data.short != "":
		return data.short
	var parts := []
	for i in data.effects.size():
		parts.append("{%d}{%s}" % [i, data.effects[i].icon()])
	if data.condition != null and MARKER.has(data.condition.id):
		parts.append("{%s}" % MARKER[data.condition.id])
	return " ".join(parts)


static func _num(game, d, i: int) -> String:
	return d.data.effects[i].shown_caption(game, d) if i < d.data.effects.size() else ""


static func _val(d, i: int) -> String:
	return d.data.effects[i].shown_value(d) if i < d.data.effects.size() else ""


## What is drawn under the hand domino d: chips {k: icon name or "", num: text or "", fx: is it an effect}.
## When ok is false (the domino cannot be played) the effects become one red X ("x") and the markers stay.
static func short_chips(game, d, ok: bool) -> Array:
	var tpl := short_template(d.data)
	var chips := _chips(game, d, tpl)
	var named := used(tpl)
	var last := -1
	for i in chips.size():
		if chips[i].fx:
			last = i
	for i in d.data.effects.size():
		if not named.has(i):                     # an effect the text does not name (an upgrade added it)
			var chip := {"k": d.data.effects[i].icon(), "num": _num(game, d, i), "fx": true}
			last += 1
			chips.insert(last if last >= 0 else chips.size(), chip)
	chips = _follow_condition(d.data, chips)
	if ok:
		return chips
	var out := []
	var shown_x := false
	for ch in chips:
		if not ch.fx:
			out.append(ch)
		elif not shown_x:
			out.append({"k": "x", "num": "", "fx": true})
			shown_x = true
	return out


## Markers follow the level: the marker of this level's play condition is shown (added when the text does not
## have it) and the marker of a condition this level does not have is dropped.
static func _follow_condition(data, chips: Array) -> Array:
	var want := ""
	if data.condition != null and MARKER.has(data.condition.id):
		want = MARKER[data.condition.id]
	var out := []
	var has := false
	for ch in chips:
		if ch.k != "" and MARKER.values().has(ch.k) and not ch.fx:
			if ch.k != want:
				continue
			has = true
		out.append(ch)
	if want != "" and not has:
		out.append({"k": want, "num": "", "fx": false})
	return out


static func _chips(game, d, tpl: String) -> Array:
	var out := []
	var pending = null             # a number waiting for the icon that follows it
	for t in tokens(tpl):
		if t.t == "num" or t.t == "val":
			if pending != null:
				out.append(pending)
			pending = {"k": "", "num": _num(game, d, t.i) if t.t == "num" else _val(d, t.i), "fx": true}
		elif t.t == "icon":
			if pending != null and pending.k == "":
				pending.k = t.s
				out.append(pending)
				pending = null
			else:
				out.append({"k": t.s, "num": "", "fx": not MARKER.values().has(t.s)})
		else:
			if pending != null:
				out.append(pending)
				pending = null
			for word in t.s.split(" ", false):
				out.append({"k": "", "num": word, "fx": false})
	if pending != null:
		out.append(pending)
	return out


static func _tinted(rt: RichTextLabel, text: String, on: bool, tint: Color) -> void:
	if on:
		rt.push_color(tint)
	rt.append_text(text)
	if on:
		rt.pop()


## A number of a long text: when it comes from the pips it is written with their dice (pip_formula.gd), else as a number.
static func _number(rt: RichTextLabel, game, d, i: int, base: bool, on: bool, tint: Color) -> void:
	var rich := PipFormula.rich_value(game, d, i, base)
	if rich == "":
		_tinted(rt, _val(d, i) if base else _num(game, d, i), on, tint)
		return
	if on:
		rt.push_color(tint)
	PipFormula.append(rt, rich)
	if on:
		rt.pop()


## Outside a battle there is no board or hand to count, so the "{0} now" that ends some texts is left out
## ("...pip on the board: {0} now." reads "...pip on the board.").
static func without_now(game, tpl: String) -> String:
	if game != null and game.in_battle:
		return tpl
	if _now_re == null:
		_now_re = RegEx.new()
		_now_re.compile("\\s*:?\\s*\\{\\d+\\}\\s+now")
	return _now_re.sub(tpl, "", true)


## Write a long text template into a RichTextLabel: icons as pictures, numbers worked out.
## changed (effect index -> true) tints the numbers of those effects with the colour tint (an upgrade shown next to the old card).
static func append_long(rt: RichTextLabel, game, d, tpl: String, changed: Dictionary = {}, tint: Color = Color.WHITE,
		link_effects: bool = false) -> void:
	tpl = without_now(game, tpl)
	for t in tokens(tpl):
		match t.t:
			"text":
				rt.append_text(Glossary.highlight(t.s))
			"num", "val":
				if link_effects:
					rt.push_meta("fx:%d" % t.i)
				_number(rt, game, d, t.i, t.t == "val", changed.has(t.i), tint)
				if link_effects:
					rt.pop()
			"icon":
				if Icons.exists(t.s):
					rt.add_image(Icons.texture(t.s), Icons.size_of(t.s), Icons.size_of(t.s))
					var icons: Array = rt.get_meta("icons", [])
					if not icons.has(t.s):
						icons.append(t.s)
						rt.set_meta("icons", icons)
				else:
					rt.append_text("{%s}" % t.s)
	if not tpl.ends_with("\n"):
		rt.append_text("\n")
