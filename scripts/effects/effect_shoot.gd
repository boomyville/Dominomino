extends "res://scripts/effects/effect_targets.gd"
## Shoot: discard arrow dominoes from your hand, one hit for each. A hit deals this effect's number plus the arrow's bonus
## (effect_arrow.gd). "pick" says how many arrows, as for every effect_targets action: choose (exactly "count"), up_to, any.
## With no arrow in your hand it does nothing (Shoot also has a play condition, so it cannot be played then).


func verb() -> String:
	return "shoot"


func icon() -> String:
	return "damage"


func is_attack() -> bool:
	return true


func targets_enemy() -> bool:
	return true


## You always shoot at least one arrow.
func at_least() -> int:
	return 1


func can_target(d) -> bool:
	return d != null and d.data.categories.has("arrow")


## The arrow's own number. Read raw, so Enhance is not added a second time (it is in value() already).
func bonus(arrow) -> int:
	for e in arrow.data.effects:
		if e.kind == "arrow":
			return int(e.b)
	return 0


func prompt(n_text: String) -> String:
	return "Choose %s to shoot, then press Shoot." % n_text.replace("domino", "arrow")


func text(game, s: int) -> String:
	var what := "an arrow"
	if pick == "up_to":
		what = "1 to %d arrows" % count
	elif pick == "any":
		what = "1 or more arrows"
	return "Shoot %s from your hand (discard): %d damage + its Sharp%s" % [what, attack_value(game, value(s)), "" if pick == "choose" else " each"]


func caption(game, s: int) -> String:
	return str(attack_value(game, value(s)))


func caption_for(game, _domino, s: int) -> String:
	return caption(game, s)


func output_now(_game, _domino, _sim = null) -> int:
	return -1


## The arrows are picked before the animation (see Game.run_fx).
func choose_first(game, domino) -> void:
	game.play_vars["arrows"] = await targets(game, domino)


func apply(game, domino, s: int) -> void:
	if not game.play_vars.has("arrows"):      # a shot that is not the first effect picks at its own turn
		await super.apply(game, domino, s)
		return
	var arrows: Array = game.play_vars["arrows"]
	game.play_vars.erase("arrows")
	if arrows.is_empty():
		produce(game, 0)
		return
	await do_all(game, arrows, s)


func do_all(game, arrows: Array, s: int) -> void:
	var extra := []
	for d in arrows:                      # read before they leave the hand
		extra.append(bonus(d))
	_discard_chosen(game, arrows)
	for i in extra.size():
		if game.foe.hp <= 0:
			break
		attack(game, value(s) + extra[i])
		game.ui.refresh()
		await game.ui.hit_beat(i < extra.size() - 1)


## The preview takes your best arrows.
func preview(game, domino, s: int, sim: Dictionary) -> void:
	var extra := []
	for d in pool(game, domino):
		extra.append(bonus(d))
	extra.sort()
	extra.reverse()
	if pick != "any":
		extra = extra.slice(0, count)
	for x in extra:
		sim_attack(game, sim, value(s) + x)
