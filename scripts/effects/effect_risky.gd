extends "res://scripts/effects/effect.gd"
## Risky Manoeuvre: draw "n" dominoes, discard random dominoes of your hand equal to a pip of what you drew, and gain energy equal to
## another pip of it. "pick": lowest = discard the lowest pip drawn and gain the highest; highest = discard the highest pip and gain the lowest.
## (The pips of every domino drawn count, both halves.)

var pick := "lowest"
var count := 1:
	get:
		return boosted(count)


func setup(row: Dictionary) -> void:
	super.setup(row)
	pick = str(row.get("pick", "lowest"))
	count = maxi(1, int(row.get("n", 1)))


func icon() -> String:
	return "draw"


func text(_game, _s: int) -> String:
	var what := "a domino" if count == 1 else "%d dominoes" % count
	var of := "the drawn domino" if count == 1 else "the %d drawn dominoes" % count
	var lose := "lowest" if pick == "lowest" else "highest"
	var gain := "highest" if pick == "lowest" else "lowest"
	return "Draw %s. Discard random dominoes from your hand equal to the %s pip of %s. Gain energy equal to its %s pip" % [what, lose, of, gain] \
			if count == 1 else "Draw %s. Discard random dominoes from your hand equal to the %s pip of %s. Gain energy equal to their %s pip" % [what, lose, of, gain]


func apply(game, _domino, _s: int) -> void:
	var lo := 7
	var hi := -1
	var got := 0
	for i in count:
		if game.draw_one():
			var d = game.hand.back()
			lo = mini(lo, maxi(0, mini(d.a, d.b)))
			hi = maxi(hi, maxi(0, maxi(d.a, d.b)))
			got += 1
			game.announce_new_card()
		game.ui.refresh()
		await game.ui.pause(0.22)
	game.ui.fresh(-1)
	if got == 0:
		return
	var discards: int = lo if pick == "lowest" else hi
	var energy: int = hi if pick == "lowest" else lo
	for i in discards:
		if not game.discard_random_from_hand():
			break
		game.ui.refresh()
		await game.ui.pause(0.15)
	if energy > 0:
		game.gain_energy(energy)
