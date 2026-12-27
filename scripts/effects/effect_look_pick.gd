extends "res://scripts/effects/effect.gd"
## Look at the top dominoes of your draw pile, draw some of them and discard the rest (Rummage). The number of the effect is how many
## you look at, "n" how many you draw ("pick": "choose" = exactly that many, "any" = as many as you want).
const Options = preload("res://scripts/options.gd")

var count := 1:
	get:
		return boosted(count)
var pick := "choose"


func setup(row: Dictionary) -> void:
	super.setup(row)
	count = maxi(1, int(row.get("n", 1)))
	pick = str(row.get("pick", "choose"))


func text(_game, s: int) -> String:
	var draw := "as many as you want" if pick == "any" else str(count)
	return "Look at the top %d dominoes of your draw pile. Draw %s, discard the others" % [value(s), draw]


func icon() -> String:
	return "draw"


func draws_or_picks() -> bool:
	return true


func act(game, user, _target, n: int) -> void:
	user.look_and_pick(game, n, count, pick == "any")


func apply(game, _domino, s: int) -> void:
	var look: Array = []
	for k in mini(value(s), game.stack.size()):
		look.append(game.stack[game.stack.size() - 1 - k])        # (the top of the pile is its end: the top one is listed first)
	if look.is_empty():
		game.ui.toast("Your draw pile is empty", "warn")
		return
	var room: int = maxi(0, game.MAXH - game.hand.size())
	var most: int = mini(look.size() if pick == "any" else count, look.size())
	most = mini(most, room) if room > 0 else 0
	var least: int = 0 if pick == "any" else most
	var chosen := []
	if most > 0:
		if least == look.size():
			chosen = look.duplicate()                          # nothing to choose: they all come
		else:
			var what := "any number of them" if pick == "any" else ("%d of them" % most)
			var picks: Array = await Options.many(game.ui, "Draw from the top %d" % look.size(),
					"Choose %s to draw. The others are discarded." % what, look.duplicate(), least, most, "", "Draw", "Draw none")
			chosen = Options.items_at(look, picks).slice(0, most)
	for d in chosen:
		game.draw_specific(d)
		game.announce_new_card()
		game.ui.refresh()
		await game.ui.pause(0.22)
	var rest: Array = look.filter(func(d): return not chosen.has(d))
	game.discard_from_stack(rest)
	game.ui.refresh()
	game.ui.fresh(-1)
