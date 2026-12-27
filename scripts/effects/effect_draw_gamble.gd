extends "res://scripts/effects/effect.gd"
## Draw a domino and compare its pips with this one's (Cutting Edge). The number of the effect is the damage when the pips of the drawn
## domino add up to LESS than this domino's. Otherwise "ed" damage plus "ev" Vulnerable on the enemy; when they are EQUAL and "eq" is
## set, "eq" damage instead. Nothing drawn (empty pile or full hand) counts as "otherwise".

const StatusEffect = preload("res://scripts/effects/effect_status.gd")

var else_damage := 0
var else_vulnerable := 0
var equal_damage := 0


func setup(row: Dictionary) -> void:
	super.setup(row)
	else_damage = int(row.get("ed", 0))
	else_vulnerable = int(row.get("ev", 0))
	equal_damage = int(row.get("eq", 0))


func is_attack() -> bool:
	return true


func icon() -> String:
	return "damage"


func _own(domino) -> String:
	return str(domino.total()) if domino != null else "its pips"


func text_for(game, domino, s: int) -> String:
	var t := "Draw a domino. If its pips add up to less than this domino's (%s), deal %d damage. Otherwise deal %d damage" % [_own(domino), _shown(game, value(s)), _shown(game, else_damage)]
	if else_vulnerable > 0:
		t += " and apply %d Vulnerable" % else_vulnerable
	if equal_damage > 0:
		t += ". If they are equal, deal %d damage" % _shown(game, equal_damage)
	return t


func text(game, s: int) -> String:
	return text_for(game, null, s)


func caption_for(game, _domino, s: int) -> String:
	return str(_shown(game, value(s)))


## With Fury, Vulnerable and the rest in a battle; the plain number outside one.
func _shown(game, base: int) -> int:
	return attack_value(game, base) if game != null and game.in_battle else base


func apply(game, domino, s: int) -> void:
	var own: int = domino.total()
	var drawn := -1
	if game.hand.size() < game.MAXH and not game.stack.is_empty():
		var top = game.stack[game.stack.size() - 1]
		drawn = top.total()
		game.draw_specific(top)
		game.announce_new_card()
		game.ui.refresh()
		await game.ui.pause(0.3)
		game.ui.fresh(-1)
	if drawn >= 0 and drawn < own:
		attack(game, value(s))
	elif drawn >= 0 and drawn == own and equal_damage > 0:
		attack(game, equal_damage)
	else:
		attack(game, else_damage)
		if else_vulnerable > 0:
			StatusEffect.give(game, "vulnerableE", else_vulnerable)


func preview(game, domino, s: int, sim: Dictionary) -> void:
	sim_attack(game, sim, value(s))
