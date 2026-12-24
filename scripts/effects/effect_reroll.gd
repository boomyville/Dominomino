extends "res://scripts/effects/effect_targets.gd"
## Reroll the pips of dominoes in your hand (see effect_targets.gd for which). It produces the dominoes it rerolled.


func verb() -> String:
	return "reroll"


func past() -> String:
	return "rerolled"


func icon() -> String:
	return "reroll_all" if pick == "all" else "reroll"


func do_all(game, targets: Array, _s: int) -> void:
	produce(game, targets.size())
	if targets.size() == game.hand.size():
		await game.reroll_hand()
		return
	for d in targets:
		await game.reroll_card(game.hand.find(d))


func can_target(d) -> bool:
	return d != null and not d.all_special()
