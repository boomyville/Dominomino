extends "res://scripts/effects/effect.gd"
## Base for the effects that DO something TO dominoes: discard, reroll, upgrade, uptick, mark. The row says WHICH dominoes ("pick"),
## the child class says what is done to them, so any action works on any selection:
##   pick   all (every domino of your hand; "where": "hand+stack" adds your stack)   type ("domino_type": every attack or skill)
##          random ("count" of them)   choose (you choose exactly "count", or all of them when there are fewer)
##          up_to (you choose at most "count")   any (you choose as many as you like, none too)
## "Uptick 3 random dominoes" is {"type": "uptick", "pick": "random", "count": 3, "scaling": "fixed", "amount": 1}.
## A child says verb() / past() ("discard" / "discarded"), what it can touch (can_target) and what it does (do_all). The selection, the
## choice window, the line of text ("Discard 2 random dominoes in your hand") and the number it produces (how many it did it to, for
## the effects chained to it with "from") are all here.

const Options = preload("res://scripts/options.gd")

var pick := "all"
var count := 1:
	get:
		return boosted(count)
var ty := "attack"
var scope := "hand"
var has_pip := -1          # only dominoes with this pip on one of their halves (Landslide); -1 = any


func setup(row: Dictionary) -> void:
	super.setup(row)
	pick = str(row.get("pick", "all"))
	count = int(row.get("n", 1))
	ty = str(row.get("ty", "attack"))
	scope = str(row.get("w", "hand"))
	has_pip = int(row.get("hp", -1))


## ---- what a child says ----

func verb() -> String:
	return "do something to"


func past() -> String:
	return "changed"


func can_target(d) -> bool:
	return d != null


## The fewest an "up_to" or "any" choice may tick.
func at_least() -> int:
	return 0


## An action on "every other domino" leaves the domino being played alone (upgrade does).
func leaves_played() -> bool:
	return false


## Do it to these dominoes (they are in your hand or stack).
func do_all(_game, _targets: Array, _s: int) -> void:
	pass


## The end of the line ("this battle", "by 2") and what the choice window says.
func line_end(_s: int) -> String:
	return ""


func change_kind() -> String:
	return ""


func prompt(n_text: String) -> String:
	return "Choose %s to %s, then press %s." % [n_text, verb(), verb().capitalize()]


## ---- the selection ----

## Which dominoes can be touched now: your hand (the played domino has usually left it already) and perhaps your stack, of the type asked, that the action can touch.
func pool(game, domino) -> Array:
	var out := []
	var piles := [game.hand, game.stack] if scope == "hand+stack" else [game.hand]
	for pile in piles:
		for d in pile:
			if d != null and not (leaves_played() and d == domino) and can_target(d) and (pick != "type" or d.type() == ty) and (has_pip < 0 or d.a == has_pip or d.b == has_pip):
				out.append(d)
	return out


## You pick one with a click (a domino to reroll or uptick), the other choices tick several and press a button.
func single_pick() -> bool:
	return pick == "choose" and count == 1 and ["reroll", "uptick", "mark"].has(verb())


func targets(game, domino) -> Array:
	var p := pool(game, domino)
	match pick:
		"all", "type":
			return p
		"random":
			game.rshuffle(p)
			return p.slice(0, count)
		"choose", "up_to", "any":
			if p.is_empty():
				return []
			var most: int = p.size() if pick == "any" else mini(count, p.size())
			var least: int = most if pick == "choose" else mini(at_least(), most)
			if least == p.size() and not single_pick():            # nothing to choose: they all go
				return p
			if single_pick():
				var c: int = await Options.single(game.ui, verb().capitalize() + " a domino", prompt("a domino"), p.duplicate(), "", change_kind())
				return [p[c]] if c >= 0 and c < p.size() else []
			var what := "any number of dominoes" if pick == "any" else ("%d dominoes" % most if pick == "choose" else "up to %d dominoes" % most)
			var picks: Array = await Options.many(game.ui, verb().capitalize() + (" a domino" if most == 1 else " dominoes"), prompt(what), p.duplicate(), least, most, change_kind(), verb().capitalize(), (verb().capitalize() + " none") if least == 0 else "")
			return Options.items_at(p, picks).slice(0, most)
	return []


## "every domino in your hand", "2 random dominoes in your hand", "up to 3 dominoes of your choice".
func phrase() -> String:
	var p := _phrase()
	if has_pip < 0:
		return p
	var with := " with a :%s: pip" % Elements.icon(has_pip)
	if p.contains("of your choice"):
		return p.replace("of your choice", "of your choice" + with)
	return p.replace(" in your hand", with + " in your hand")


func _phrase() -> String:
	match pick:
		"all":
			return "every domino in your hand and in your stack" if scope == "hand+stack" else "every domino in your hand"
		"type":
			return "every %s in your hand" % ty
		"random":
			return "a random domino in your hand" if count == 1 else "%d random dominoes in your hand" % count
		"choose":
			return "a domino of your choice" if count == 1 else "%d dominoes of your choice" % count
		"up_to":
			return "up to %d dominoes of your choice" % count
		"any":
			return "any number of dominoes of your choice"
	return "dominoes"


func text(_game, s: int) -> String:
	return "%s %s%s" % [verb().capitalize(), phrase(), line_end(s)]


## When what is touched is known before it is played (everything, or every one of a type) the line says how many: "(2 now)".
func text_for(game, domino, s: int) -> String:
	var t := text(game, s)
	var n := output_now(game, domino)
	return t + (now_note(game, n) if n >= 0 and pick == "type" else "")


func output_now(game, domino, _sim = null) -> int:
	if game == null or not game.in_battle or not ["all", "type"].has(pick):
		return -1
	# (the domino being played has left the hand by the time this runs, so it never counts itself)
	return pool(game, domino).filter(func(d): return d != domino).size()


func output_phrase() -> String:
	return "for each domino %s" % past()


func apply(game, domino, s: int) -> void:
	var t: Array = await targets(game, domino)
	if t.is_empty():
		produce(game, 0)
		return
	await do_all(game, t, s)
