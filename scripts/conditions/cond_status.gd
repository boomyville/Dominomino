extends "res://scripts/conditions/condition.gd"
## Play conditions about a status (Fury, Power, Boost ...), for any status combatant.gd knows, so a new status works
## here as soon as it is registered there. Its id is "s:<who>:<op>:<X>:<status>": who p (you) or e (the enemy),
## op ge (at least X) or lt (less than X), e.g. "s:p:ge:3:fury" = you have at least 3 Fury. dominoes.json writes these as
## have_at_least_3_condition_fury (domino_schema.gd STATUS_PATTERNS). "impair" is Fury below 0.
## A status that is simply on or off (Status.numbered() false) ignores X: "at least" = you have it, "less than" = not.

const Combatant = preload("res://scripts/combatant.gd")

const WHO := ["p", "e"]
const OPS := ["ge", "lt"]

var who := "p"
var op := "ge"
var x := 0
var status_id := ""


## Every status a condition can name.
static func statuses() -> Array:
	return Combatant.STATUS_ORDER + ["impair"]


static func valid(rule_id: String) -> bool:
	var p := rule_id.split(":")
	return p.size() == 5 and p[0] == "s" and WHO.has(p[1]) and OPS.has(p[2]) and p[3].is_valid_int() \
			and statuses().has(p[4])


## Is the status a number (Fury 3) rather than simply on or off?
static func numbered(status: String) -> bool:
	if status == "impair":
		return true
	var s = Combatant._make_status(status)
	return s == null or s.numbered()


## numbered() for this condition's status (a test can pretend a status is on / off only).
func is_numbered() -> bool:
	return numbered(status_id)


func configure(rule_id: String) -> void:
	id = rule_id
	var p := rule_id.split(":")
	who = p[1]
	op = p[2]
	x = int(p[3])
	status_id = p[4]
	var subject := "you have" if who == "p" else "the enemy has"
	var shown := status_id.capitalize()
	if not is_numbered():
		text = "%s %s" % [subject, shown] if op == "ge" else "%s no %s" % [subject, shown]
	elif op == "ge":
		text = "%s at least %d %s" % [subject, x, shown]
	elif x <= 1:
		text = "%s no %s" % [subject, shown]
	else:
		text = "%s less than %d %s" % [subject, x, shown]


## How much of the status the combatant has (Impair: how far Fury is below 0).
func amount(game) -> int:
	var c = game.pl if who == "p" else game.foe
	if c == null:
		return 0
	if status_id == "impair":
		return maxi(0, -c.value("fury"))
	if status_id == "fury":
		return maxi(0, c.value("fury"))
	return c.value(status_id)


func met(game, _i: int) -> bool:
	var v := amount(game)
	if not is_numbered():
		return (v > 0) == (op == "ge")
	return v >= x if op == "ge" else v < x
