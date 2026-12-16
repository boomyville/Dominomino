extends "res://scripts/effects/effect.gd"
## Discard every domino of one type ("ty": attack or skill) from your hand. It gives nothing by itself: chain a "perDiscard"
## effect after it for the reward (Scrap Shield).

var ty := "attack"


func setup(row: Dictionary) -> void:
	super.setup(row)
	ty = row.get("ty", "attack")


func icon() -> String:
	return "discard"


## The dominoes of that type in your hand (this one does not count).
func _count(game, domino) -> int:
	var n := 0
	if game == null or not game.in_battle:
		return 0
	for d in game.hand:
		if d != domino and d.type() == ty:
			n += 1
	return n


func text_for(game, domino, _s: int) -> String:
	return "Discard every %s in your hand%s" % [ty, now_note(game, _count(game, domino))]


func apply(game, _domino, _s: int) -> void:
	var gone := 0
	for i in range(game.hand.size() - 1, -1, -1):
		if game.hand[i].type() == ty:
			game.discard_hand_card(i)
			gone += 1
	produce(game, gone)
	game.ui.refresh()
	await game.ui.pause(0.3)


func output_now(game, domino, _sim = null) -> int:
	return _count(game, domino) if game != null and game.in_battle else -1


func output_phrase() -> String:
	return "for each domino discarded"
