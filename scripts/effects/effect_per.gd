extends "res://scripts/effects/effect.gd"
## Base for "count something, then do something for it": damage for every skill in your hand, Fury for every time you lost HP ...
## A child class only says WHAT is counted (count) and how it reads (line); this class does the rest: the number under a hand
## domino, the "(N now)" note, the damage preview and the doing.
##   count(game, domino, sim)   the thing that is counted, now (sim = the preview copies {pl, foe}, or null)
##   amount(game, domino, s, sim) the number that goes into the outcome (default: the effect's number times the count)
##   line(game, domino, s)      the text without the "(N now)" note
## "outcome" says what the amount becomes (see deliver): "damage" (an attack, so Fury, Power and Boost apply), "shield", "draw",
## "energy", or any status of effect_status.gd ("fury" ...).
## A new "per X" effect is a few lines: a count and a line, plus a row in the catalogue (see effect_factory.gd).

const StatusEffect = preload("res://scripts/effects/effect_status.gd")

var outcome := "damage"


func is_attack() -> bool:
	return outcome == "damage"


func icon() -> String:
	return "damage" if outcome == "damage" else outcome


## Give the amount: this is the one place that knows how each outcome is paid. kind is the outcome unless a caller pays another
## one (an effect that gives two things for every X: draw and energy).
func deliver(game, n: int, kind: String = "") -> void:
	match kind if kind != "" else outcome:
		"damage":
			attack(game, n)
		"shield":
			CreatureCmd.gain_shield(game, game.pl, n)
		"draw":
			game.draw(n)
		"energy":
			game.gain_energy(n)
		var st:
			StatusEffect.give(game, st, n)


func count(_game, _domino, _sim = null) -> int:
	return 0


func amount(game, domino, s: int, sim = null) -> int:
	return value(s) * count(game, domino, sim)


func line(_game, _domino, _s: int) -> String:
	return ""


## What the player sees as the result: the damage after Fury and the rest, or the plain number for anything else.
func shown_amount(game, domino, s: int) -> int:
	var n := amount(game, domino, s)
	return attack_value(game, n) if outcome == "damage" else n


func text_for(game, domino, s: int) -> String:
	return line(game, domino, s) + now_note(game, shown_amount(game, domino, s))


func caption_for(game, domino, s: int) -> String:
	return str(shown_amount(game, domino, s))


func apply(game, domino, s: int) -> void:
	deliver(game, amount(game, domino, s))


func preview(game, domino, s: int, sim: Dictionary) -> void:
	var n := amount(game, domino, s, sim)
	if outcome == "damage":
		sim_attack(game, sim, n)
	elif StatusEffect.knows(outcome):
		StatusEffect.give_to_copies(sim, outcome, n)
