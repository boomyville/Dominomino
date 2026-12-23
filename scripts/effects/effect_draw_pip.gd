extends "res://scripts/effects/effect.gd"
## Look at the top "n" dominoes of your draw pile and draw every one that has the pip ("p": pip_number). The others stay where they
## are (Snowball). It produces how many it drawn, so "deal damage for each" is an effect chained to it with "from".

var look := 3:
	get:
		return boosted(look)


func setup(row: Dictionary) -> void:
	super.setup(row)
	look = maxi(1, int(row.get("n", 3)))


func text(_game, _s: int) -> String:
	return "Look at the top %d dominoes of your draw pile. Draw any with a :%s: pip (the others stay)" % [look, Elements.icon(link_pip)]


func icon() -> String:
	return Elements.icon(link_pip)


func output_phrase() -> String:
	return "for each domino drawn"


func apply(game, _domino, _s: int) -> void:
	var top: Array = []
	for k in mini(look, game.stack.size()):
		top.append(game.stack[game.stack.size() - 1 - k])
	var got := 0
	for d in top:
		if d.a != link_pip and d.b != link_pip:
			continue
		if game.hand.size() >= game.MAXH:
			game.ui.hand_full()
			break
		game.draw_specific(d)
		got += 1
		game.announce_new_card()
		game.ui.refresh()
		await game.ui.pause(0.22)
	produce(game, got)
	game.ui.fresh(-1)
