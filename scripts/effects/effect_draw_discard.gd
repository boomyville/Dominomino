extends "res://scripts/effects/effect.gd"
## Draw dominoes, then discard the ones of one kind among THOSE DRAWN (the rest of the hand is left alone). The number of
## the effect is how many to draw. "kept_damage" (Aggression) deals that much for every drawn domino you keep, as one hit.
##   ddAtk discards attacks, ddSkl skills, ddNonAtk everything but attacks, ddNonSkl everything but skills

var kept_damage := 0


func setup(row: Dictionary) -> void:
	super.setup(row)
	kept_damage = int(row.get("kd", 0))


## Would a drawn domino of this type ("attack" or "skill") be thrown away?
func discards(type_id: String) -> bool:
	match kind:
		"ddAtk":
			return type_id == "attack"
		"ddSkl":
			return type_id == "skill"
		"ddNonAtk":
			return type_id != "attack"
	return type_id != "skill"


func is_attack() -> bool:
	return kept_damage > 0


func icon() -> String:
	return "draw"


func draws_or_picks() -> bool:
	return true


func text(game, s: int) -> String:
	var what: String = {"ddAtk": "attack", "ddSkl": "skill", "ddNonAtk": "non-attack", "ddNonSkl": "non-skill"}[kind]
	var t := "Draw %d dominoes. Discard the %s dominoes drawn" % [value(s), what]
	if kept_damage > 0:
		var hit: int = attack_value(game, kept_damage) if game != null and game.in_battle else kept_damage
		t += ". Deal %d damage for each one you keep" % hit
	return t


func apply(game, _domino, s: int) -> void:
	var drawn := []
	for i in value(s):
		if game.draw_one():
			drawn.append(game.hand.back())
			game.announce_new_card()
		game.ui.refresh()
		await game.ui.pause(0.22)
	game.ui.fresh(-1)
	var kept := 0
	for d in drawn:
		if not game.hand.has(d):
			continue
		if discards(d.type()):
			game.discard_hand_card(game.hand.find(d))
			await game.ui.pause(0.15)
		else:
			kept += 1
	if kept > 0 and kept_damage > 0:
		attack(game, kept_damage * kept)
