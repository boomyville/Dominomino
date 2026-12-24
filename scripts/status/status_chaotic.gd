extends "res://scripts/status/status.gd"
## Chaotic: every domino you draw becomes volatile (both halves can be any pip, and change at the start of every turn).
## It is on or off (numbered() is false), lasts the whole battle and is usually given by an artifact
## ({"on": "battle", "do": "chaotic", "v": 1} in relics.gd). The domino is changed for this battle only.

const PipSpec = preload("res://scripts/pip_spec.gd")


func _init() -> void:
	id = "chaotic"


func numbered() -> bool:
	return false


func after_card_drawn(game, ctx: Dictionary) -> void:
	if value <= 0 or game == null or owner != game.pl or ctx.get("card") == null:
		return
	var d = ctx.card
	for i in 2:
		if d.specs[i].special():
			continue
		d.specs[i] = PipSpec.new(0, PipSpec.MAX_PIP, PipSpec.VOLATILE)
	d.rolled = true          # it keeps the pips it was drawn with until the next turn


func text() -> String:
	return "Chaotic" if value > 0 else ""


func icon_id() -> String:
	return "volatile"


func label() -> String:
	return "Chaotic"


func number() -> String:
	return ""
