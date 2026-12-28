extends "res://scripts/conditions/condition.gd"
## One class for every "a number compared with X" condition. Its id is "n:<measure>:<op>:<X>" (or
## "n:<measure>:<op>:<X>:<Y>" when the measure needs a second number, such as the pip in "pips"), for example
## "n:tPlay:le:2" = you have played 2 or fewer dominoes this turn. dominoes.json writes these as readable names with the
## number in them (played_2_or_fewer_this_turn), see PATTERNS in domino_schema.gd, so any X works without a new class.
## Add a measure: one entry in MEASURES, one line in measure(), and a pattern in domino_schema.gd.

## measure -> the sentence it finishes "Only if ..." with; %s is the comparison ("3 or more"). mass: "less than"
## instead of "fewer than" (shield, HP, energy).
const MEASURES := {
	"tPlay": {"text": "you have played %s dominoes this turn"},
	"bPlay": {"text": "you have played %s dominoes this battle"},
	"turn": {"text": "it is turn %s of the battle", "le": "%d or earlier", "ge": "%d or later"},
	"hand": {"text": "you hold %s dominoes"},
	"pips": {"text": "your other dominoes have %s %d pips"},
	"kinds": {"text": "your hand has %s different pip numbers from %d to 6"},
	"stack": {"text": "your stack has %s dominoes"},
	"disc": {"text": "your discard pile has %s dominoes"},
	"sh": {"text": "you have %s shield", "mass": true},
	"shOver": {"text": "your shield is %s above your max shield", "mass": true},
	"hp": {"text": "you have %s HP", "mass": true},
	"lives": {"text": "you have %s lives"},
	"hpLost": {"text": "you have lost HP %s times this battle"},
	"energy": {"text": "you have %s energy", "mass": true},
	"enHp": {"text": "the enemy has %s HP", "mass": true},
	"hpPct": {"text": "your HP is %s percent of your max HP", "mass": true, "le": "%d or less", "ge": "%d or more"},
	"enHpPct": {"text": "the enemy's HP is %s percent of its max HP", "mass": true, "le": "%d or less", "ge": "%d or more"},
	"enSh": {"text": "the enemy has %s shield", "mass": true},
	"atkHand": {"text": "you have %s other attack dominoes in hand"},
	"sklHand": {"text": "you have %s other skill dominoes in hand"},
	"arrows": {"text": "you have %s other arrow dominoes in hand"},
	"atkPlay": {"text": "you have played %s attacks this turn"},
	"sklPlay": {"text": "you have played %s skills this turn"},
	"lastAtk": {"text": "the last %s dominoes you played this turn were attacks", "ge": "%d"},
	"lastSkl": {"text": "the last %s dominoes you played this turn were skills", "ge": "%d"},
	"enAtk": {"text": "the enemy intends %s damage", "mass": true},
	"hpGap": {"text": "the enemy has %s HP than you", "mass": true},
	"maxGap": {"text": "the enemy has %s HP than your max HP", "mass": true},
}
## Percent measures: compared as value * 100 against X * max, so 25 of 51 HP is not "50 percent or less".
const PERCENT := ["hpPct", "enHpPct"]
const OPS := ["le", "ge", "lt", "gt"]

var measure_id := ""
var op := "le"
var x := 0
var y := 0


## Is this a well-formed count id ("n:hand:ge:4")?
static func valid(rule_id: String) -> bool:
	var p := rule_id.split(":")
	if p.size() < 4 or p.size() > 5 or p[0] != "n" or not MEASURES.has(p[1]) or not OPS.has(p[2]):
		return false
	for k in range(3, p.size()):
		if not p[k].is_valid_int():
			return false
	return (p.size() == 5) == (p[1] == "pips" or p[1] == "kinds")      # these two need a second number


func configure(rule_id: String) -> void:
	id = rule_id
	var p := rule_id.split(":")
	measure_id = p[1]
	op = p[2]
	x = int(p[3])
	y = int(p[4]) if p.size() > 4 else 0
	hand_size = measure_id == "hand"
	text = _text()


## Wordings that read better than the general one.
const SPECIAL := {
	"n:tPlay:le:0": "no domino has been played yet this turn",
	"n:turn:le:1": "it is the first turn of the battle",
	"n:turn:ge:2": "it is not the first turn of the battle",
	"n:lives:gt:1": "you have more than 1 life",
	"n:atkHand:le:0": "you have no attack dominoes in hand",
	"n:sklHand:le:0": "you have no skill dominoes in hand",
	"n:arrows:ge:1": "you have an arrow domino in hand",
	"n:hpLost:le:0": "you have not lost HP this battle",
	"n:hpPct:le:50": "your HP is half or less",
	"n:enHpPct:le:50": "the enemy's HP is half or less",
	"n:enSh:ge:1": "the enemy has shield",
	"n:enSh:lt:1": "the enemy has no shield",
	"n:sklPlay:le:0": "you have played only attack dominoes this turn",
	"n:atkPlay:le:0": "you have played only skill dominoes this turn",
	"n:atkPlay:ge:1": "you have played an attack this turn",
	"n:sklPlay:ge:1": "you have played a skill this turn",
	"n:lastAtk:ge:1": "the last domino you played this turn was an attack",
	"n:lastSkl:ge:1": "the last domino you played this turn was a skill",
	"n:hpGap:lt:0": "the enemy has less HP than you",
	"n:maxGap:lt:0": "the enemy has less HP than your max HP",
	"n:enAtk:ge:1": "the enemy intends to attack",
	"n:enAtk:le:0": "the enemy does not intend to attack",
}
## Intents that are attacks (foe.gd).
const ATTACK_INTENTS := ["atk", "lifeatk"]


func _text() -> String:
	if SPECIAL.has(id):
		return SPECIAL[id]
	var m: Dictionary = MEASURES[measure_id]
	if measure_id == "kinds" and op == "ge" and x == 7 - y:
		return "your hand has every pip from %d to 6" % y
	var cmp := ""
	if m.has(op):
		cmp = m[op] % x
	elif op == "le" and x == 0 or op == "lt" and x == 1:
		cmp = "no"
	else:
		cmp = {"le": "%d or fewer", "ge": "%d or more", "lt": ("less than %d" if m.get("mass", false) else "fewer than %d"),
				"gt": "more than %d"}[op] % x
		if m.get("mass", false):
			cmp = cmp.replace("or fewer", "or less")
	if measure_id == "pips" or measure_id == "kinds":
		return m.text % [cmp, y]
	return m.text % cmp


## The number the condition looks at right now, for the hand domino at index i (-1: no domino, a relic asks).
func measure(game, i: int) -> int:
	match measure_id:
		"tPlay":
			# played_this_turn also counts (a turn restored from a save or the Piece of Time has it without the log)
			return maxi(game.history.count("domino_played", {"turn": game.history.turn}), 1 if game.played_this_turn else 0)
		"bPlay":
			return game.history.count("domino_played")
		"turn":
			return game.history.turn
		"hand":
			return game.hand.size()
		"pips":
			var n := 0
			for j in game.hand.size():
				if j != i:
					n += int(game.hand[j].a == y) + int(game.hand[j].b == y)
			return n
		"kinds":
			# how many different numbers from y up the whole hand shows, the domino itself included
			var seen := {}
			for d in game.hand:
				for pip in [d.a, d.b]:
					if pip >= y:
						seen[pip] = true
			return seen.size()
		"stack":
			return game.stack.size()
		"disc":
			return game.discard.size()
		"sh":
			return game.pl.shield
		"shOver":
			return game.pl.shield - game.pl.max_shield
		"hp":
			return game.pl.hp
		"lives":
			return game.lives
		"hpLost":
			return game.history.count("hp_lost", {"who": "p"})
		"energy":
			return game.energy
		"enHp":
			return game.foe.hp if game.foe != null else 0
		"hpPct":
			return game.pl.hp
		"enHpPct", "enSh":
			if game.foe == null:
				return 0
			return game.foe.hp if measure_id == "enHpPct" else game.foe.shield
		"atkHand", "sklHand":
			var n := 0
			for j in game.hand.size():
				if j != i and game.hand[j].data.has_attack() == (measure_id == "atkHand"):
					n += 1
			return n
		"arrows":
			var n := 0
			for j in game.hand.size():
				if j != i and game.hand[j].data.categories.has("arrow"):
					n += 1
			return n
		"atkPlay", "sklPlay":
			return game.history.count("domino_played", {"turn": game.history.turn, "attack": measure_id == "atkPlay"})
		"lastAtk", "lastSkl":
			# how many of this turn's plays, counting back from the last one, were of that kind
			var plays: Array = game.history.query("domino_played", {"turn": game.history.turn})
			var n := 0
			for k in range(plays.size() - 1, -1, -1):
				if bool(plays[k].get("attack", false)) != (measure_id == "lastAtk"):
					break
				n += 1
			return n
		"hpGap":
			return (game.foe.hp - game.pl.hp) if game.foe != null else 0
		"maxGap":
			return (game.foe.hp - game.pl.max_hp) if game.foe != null else 0
		"enAtk":
			var dmg := 0
			if game.foe != null:
				for it in game.foe.intent:
					if ATTACK_INTENTS.has(it.get("k", "")):
						dmg += int(it.get("v", 0))
			return dmg
	return 0


func met(game, i: int) -> bool:
	if PERCENT.has(measure_id):
		if measure_id == "enHpPct" and game.foe == null:
			return false
		var who = game.pl if measure_id == "hpPct" else game.foe
		return _compare(who.hp * 100, x * who.max_hp)
	return _compare(measure(game, i), x)


func _compare(v: int, limit: int) -> bool:
	match op:
		"le":
			return v <= limit
		"ge":
			return v >= limit
		"lt":
			return v < limit
		"gt":
			return v > limit
	return false
