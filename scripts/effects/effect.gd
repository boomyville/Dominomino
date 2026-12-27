extends RefCounted
## Base class for what a domino does when it is played. There is one child class per kind in this
## folder. Make a new effect by adding a child and registering it in effect_factory.gd.
##
## The size of an effect comes from a number s taken from the domino's pips (by default their total, 0 to 12):
## bigger pips, bigger effect. "src" in the catalogue row picks the number: sum, max, min, diff or prod (see
## pip_metric.gd), so a domino can deal damage equal to the product of its pips.
##   S = s*a + b      C = ceil(s/a) + b      F = floor(s/a) + b
##   K = b (constant) L = max(1, round(a*s + b))      N = the effect has no number

const PipMetric = preload("res://scripts/pip_metric.gd")
const DamageCmd = preload("res://scripts/cmd/damage_cmd.gd")
const PowerCmd = preload("res://scripts/cmd/power_cmd.gd")
const CreatureCmd = preload("res://scripts/cmd/creature_cmd.gd")
const Link = preload("res://scripts/effects/link.gd")
const Elements = preload("res://scripts/elements.gd")

## Enhance: while a domino's effects run, every number of theirs is this much higher (set by Game._resolve_play).
## The effects that hurt you (the drawbacks) are not raised.
static var enhance := 0
## The fighters as they will be when the effect being captioned goes off ({pl, foe} copies), after the effects before it on the
## same domino (Fury gained first, Vulnerable applied first ...). Empty: use the fighters as they are now.
static var view := {}
## Counts ("3 dominoes", "2 times", the number of hits) are numbers too: their getters use this.
static func boosted(n: int) -> int:
	return n + enhance if enhance > 0 else n


const NOT_ENHANCED := ["selfdmg", "impS", "energy", "paylife", "berserk", "endturn", "shieldPct", "unlessFatal", "pctDmg", "execute"]

var kind := ""       # data id, also the icon id in icons.gd
var mode := "N"
var a := 0.0
var b := 0.0
var hits := 1:
	get:
		return boosted(hits)
var src := "sum"     # which pip number s is: sum, max, min, diff or prod
## Chaining (see link.gd): the effect is done once for every point of what an earlier effect produced ("from": its index), or
## for everything of one kind there is now ("per": what to count). link_n is that number, only set while the effect is played,
## previewed or captioned; value() multiplies by it.
var link := -1
var per := ""
var link_n := 1
var link_pip := 1         # (for "per": "pips") which pip, and where: board or hand
var link_where := "board"
var link_ty := ""         # (for "per": "pip_dominoes") only dominoes of this type, attack or skill ("" = any)


func setup(row: Dictionary) -> void:
	kind = row.k
	mode = row.get("m", "N")
	a = float(row.get("a", 0))
	b = float(row.get("b", 0))
	hits = int(row.get("t", 1))
	src = row.get("src", "sum")
	link = int(row.get("fr", -1))
	per = str(row.get("per", ""))
	link_pip = int(row.get("p", 1))
	link_where = str(row.get("w", "board"))
	link_ty = str(row.get("ty", "")) if per == "pip_dominoes" else ""


func has_number() -> bool:
	return mode != "N"


func value(s: int) -> int:
	var n := _value(s)
	if enhance > 0 and mode != "N" and not NOT_ENHANCED.has(kind) and Link.enhanced(per):
		n += enhance
	return n * link_n


func _value(s: int) -> int:
	match mode:
		"S":
			return int(s * a + b)
		"C":
			return int(ceil(s / a)) + int(b)
		"F":
			return int(floor(s / a)) + int(b)
		"K":
			return int(b)
		"L":
			return maxi(1, int(round(a * s + b)))
	return 0


## The number s for this domino's current pips.
func size_for(domino) -> int:
	return PipMetric.of(src, domino.a, domino.b)


## The lowest and highest s the domino's pips can give while a half has no value yet (before the battle).
func size_span(domino) -> Vector2i:
	var lo := 1000
	var hi := -1
	for x in range(domino.specs[0].lo, domino.specs[0].hi + 1):
		for y in range(domino.specs[1].lo, domino.specs[1].hi + 1):
			var v := PipMetric.of(src, x, y)
			lo = mini(lo, v)
			hi = maxi(hi, v)
	return Vector2i(lo, hi)


## The line shown to the player. While the domino's pips are still a range ("1-6") the numbers in the line
## are ranges too ("Deal 12-36 damage"). A note says where the number comes from when it is not the total.
func shown_text(game, domino) -> String:
	var keep := link_n
	link_n = 1          # (the line says "for each ...", the numbers in it are the ones for one)
	var t: String
	if domino.unsettled():
		var span := size_span(domino)
		t = merge_range(text_for(game, domino, span.x), text_for(game, domino, span.y))
	else:
		var before := view
		view = _view_for(game, domino)
		t = text_for(game, domino, size_for(domino))
		view = before
	link_n = keep
	return t + link_suffix(game, domino) + PipMetric.note(src)


## The base number of the effect (damage per hit or per pip ...) before Fury, Power and Boost, as text.
func shown_value(domino) -> String:
	if domino.unsettled():
		var span := size_span(domino)
		return merge_range(str(value(span.x)), str(value(span.y)))
	return str(value(size_for(domino)))


## The number under a hand domino (a range while the pips are a range).
func shown_caption(game, domino) -> String:
	var keep := link_n
	link_n = link_now(game, domino, null)
	var out := ""
	if link_n >= 0:
		if domino.unsettled():
			var span := size_span(domino)
			out = merge_range(caption_for(game, domino, span.x), caption_for(game, domino, span.y))
		else:
			var before := view
			view = _view_for(game, domino)
			out = caption_for(game, domino, size_for(domino))
			view = before
	link_n = keep
	return out


## Copies of the fighters with the earlier effects of this domino applied. Empty outside a battle and for the first effect.
func _view_for(game, domino) -> Dictionary:
	if game == null or not game.in_battle or not is_attack():
		return {}
	var at: int = domino.data.effects.find(self)
	if at <= 0:
		return {}
	var sim := {"pl": game.pl.snapshot(), "foe": game.foe.snapshot()}
	for i in at:
		domino.data.effects[i].preview_linked(game, domino, sim)
	return sim


## ---- chaining (link.gd) ----

## What this effect produced, for the effects after it that are chained to it. Called after it is played: the effect says
## produce(game, n), what it produced is kept by the FxCursor.
func produce(game, n: int) -> void:
	game.play_vars["last"] = n


## What this effect would produce right now, if that is known before it is played (-1 = not known: a discard you choose).
func output_now(_game, _domino, _sim = null) -> int:
	return -1


## How the effects chained to this one say it: "for each domino discarded".
func output_phrase() -> String:
	return ""


## The number a chained effect is multiplied by in a caption or preview (1 = not chained, -1 = not known yet).
func link_now(game, domino, sim) -> int:
	if link >= 0:
		return domino.data.effects[link].output_now(game, domino, sim) if link < domino.data.effects.size() else 0
	if per != "":
		return Link.count(per, game, domino, sim, self)
	return 1


## The number a chained effect is multiplied by while it is played (outputs: what the earlier effects produced, by index).
func link_playing(game, domino, outputs: Dictionary) -> int:
	if link >= 0:
		return int(outputs.get(link, 0))
	if per != "":
		return Link.count(per, game, domino, null, self, true)
	return 1


## " for each domino discarded (2 now)": the end of the line of a chained effect.
func link_suffix(game, domino) -> String:
	var t := ""
	var now := -1
	if link >= 0 and link < domino.data.effects.size():
		t = domino.data.effects[link].output_phrase()
		now = domino.data.effects[link].output_now(game, domino)
	elif per != "":
		t = Link.phrase(per, self)
		now = Link.count(per, game, domino, null, self)
	if t == "":
		return ""
	return " " + t + (now_note(game, now) if now >= 0 else "")


## The preview of this effect with its chain worked out.
func preview_linked(game, domino, sim: Dictionary) -> void:
	var keep := link_n
	link_n = maxi(0, link_now(game, domino, sim))
	preview(game, domino, size_for(domino), sim)
	link_n = keep


## Two versions of the same text with different numbers become one text with ranges: "Deal 5 damage" and
## "Deal 9 damage" give "Deal 5-9 damage".
static func merge_range(t_lo: String, t_hi: String) -> String:
	if t_lo == t_hi:
		return t_lo
	var re := RegEx.new()
	re.compile("\\d+")
	var lo := re.search_all(t_lo)
	var hi := re.search_all(t_hi)
	if lo.size() != hi.size():
		return "%s to %s" % [t_lo, t_hi]
	var out := ""
	var pos := 0
	for i in lo.size():
		out += t_lo.substr(pos, lo[i].get_start() - pos)
		var x := lo[i].get_string()
		var y := hi[i].get_string()
		out += x if x == y else "%s-%s" % [x, y]
		pos = lo[i].get_end()
	return out + t_lo.substr(pos)


## Does this effect act on the enemy? (The camera pans to the enemy for it, see Settings.pan_on_action.)
func targets_enemy() -> bool:
	return is_attack()


## Does this effect count as an attack? (Attacks tick Fury / Impair and use up Boost.)
func is_attack() -> bool:
	return false


## One line for the info window.
func text(_game, _s: int) -> String:
	return ""


## The number shown next to the icon under a hand domino ("" = none).
func caption(_game, s: int) -> String:
	return str(value(s)) if has_number() else ""


## The icon shown for this effect: a kind or an icon name (see icons.gd). Defaults to the kind.
func icon() -> String:
	return Elements.icon(link_pip) if per == "pips" or per == "pip_dominoes" else kind


## text() / caption() for an effect that depends on the domino itself (for example one that counts
## its own pips). Most effects do not, so these just call text() and caption().
func text_for(game, _domino, s: int) -> String:
	return text(game, s)


func caption_for(game, _domino, s: int) -> String:
	return caption(game, s)


## " (3 now)": what a number that counts things on the board or in the hand is at this moment. Outside a battle there is
## nothing to count, so nothing is said.
func now_note(game, n: int) -> String:
	return " (%d now)" % n if game != null and game.in_battle else ""


## The damage an attack of this base size would deal right now (for text, captions, previews).
func attack_value(game, base: int) -> int:
	if not view.is_empty():
		return DamageCmd.attack_value(game, view.pl, view.foe, base)
	return DamageCmd.attack_value(game, game.pl, game.foe, base)


## Deal damage from you to the enemy through DamageCmd (modifiers, log, stats and UI included).
func attack(game, base: int) -> void:
	DamageCmd.attack(game, game.pl, game.foe, base)


## The same hit on the copies in sim ({pl, foe}). Nothing is logged or shown.
func sim_attack(game, sim: Dictionary, base: int) -> void:
	DamageCmd.attack(game, sim.pl, sim.foe, base, true)


## Work out what this effect would do to the damage preview, without changing the game. sim holds
## copies of the two combatants, {pl, foe}, and the effects of one domino run in order on them.
## Only effects that change attack damage need to override this (damage, Fury, Power, Boost ...).
## Change the copies only through the commands with silent = true (DamageCmd, PowerCmd).
func preview(_game, _domino, _s: int, _sim: Dictionary) -> void:
	pass


## Discard these dominoes of the hand (the ones a choice screen returned), one after the other. Returns how many were discarded.
func _discard_chosen(game, chosen: Array) -> int:
	var done := 0
	for d in chosen:
		var at: int = game.hand.find(d)
		if at >= 0:
			game.discard_hand_card(at)
			done += 1
	produce(game, done)
	return done


## Called before the domino's animation starts, for its first effect only: ask the player now what apply needs, so the
## choice is not made in the middle of the swing. Keep the answer in game.play_vars.
func choose_first(_game, _domino) -> void:
	pass


## Do the effect with any fighter as the one doing it: user acts, target is the other side, n is the finished number.
## Enemy dominoes go through this. An effect that an enemy may use overrides it, and its apply() calls it.
func act(_game, _user, _target, _n: int) -> void:
	push_error("Effect '%s' cannot be used by an enemy yet: give it an act()" % kind)


## The number an enemy's intent carries for this effect (0 = the effect is left out). act() gets it back as n.
func enemy_number(s: int) -> int:
	return value(s)


## Does an enemy choose or fetch dominoes with it? Such a domino is played last.
func draws_or_picks() -> bool:
	return false


## Do the effect. It may wait (await game.ui.pause) or ask the player (await game.ui.choose, see options.gd).
## Keep anything that comes after an await simple: call a helper on game instead of doing
## arithmetic inline (Godot 4.1 to 4.4 read stale values there).
func apply(_game, _domino, _s: int) -> void:
	pass
