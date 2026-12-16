extends "res://scripts/effects/effect.gd"
## Lose all of your Fury. It produces the Fury that went, so the effects chained to it ("from") can use it: Levelheaded turns it
## into shield and max shield. "pick": lose (the default), or lose_impair (you also get that much Impair).

const StatusEffect = preload("res://scripts/effects/effect_status.gd")

var pick := "lose"


func setup(row: Dictionary) -> void:
	super.setup(row)
	pick = str(row.get("pick", "lose"))


func icon() -> String:
	return "impS"


func text(_game, _s: int) -> String:
	return "Lose all of your Fury" + (" and gain that much Impair" if pick == "lose_impair" else "")


func output_now(game, _domino, sim = null) -> int:
	if game == null or not game.in_battle:
		return -1
	return maxi(0, (sim.pl if sim != null else game.pl).value("fury"))


func output_phrase() -> String:
	return "for each Fury lost"


func apply(game, _domino, _s: int) -> void:
	var n := maxi(0, game.pl.value("fury"))
	produce(game, n)
	if n <= 0:
		return
	StatusEffect.give(game, "impS", n)                   # Impair is negative Fury: n Impair cancels the Fury
	if pick == "lose_impair":
		StatusEffect.give(game, "impS", n)

