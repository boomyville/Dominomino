extends RefCounted
## Runs the effects of one domino one at a time, so an action sequence (actions.gd) can decide WHEN each part happens.
## `damage_enemy` in a sequence calls run_attack(): the effects up to and including the next attack. `effects` calls
## run_rest(): everything that is left. Effects always run in the order of the domino, each once, and a domino still stops
## when somebody has died. The Choreographer calls run_rest() when a sequence ends, so a sequence can leave effects out.

var game
var domino
var next := 0        # index of the next effect to run
var outputs := {}    # effect index -> what it produced (the effects chained to it with "from" are multiplied by it)


func _init(g, d) -> void:
	game = g
	domino = d


## Nothing left to run (or somebody died, which stops a domino).
func finished() -> bool:
	return next >= domino.data.effects.size() or game.foe.hp <= 0 or game.pl.hp <= 0


## Run effects until one of them is an attack (that one is run too), or there is nothing left.
func run_attack() -> void:
	while not finished():
		var attack: bool = domino.data.effects[next].is_attack()
		await _run_one()
		if attack:
			return


func run_rest() -> void:
	while not finished():
		await _run_one()


func _run_one() -> void:
	var i := next
	var e = domino.data.effects[i]
	next += 1
	game.play_vars["last"] = 0
	e.link_n = e.link_playing(game, domino, outputs)
	await e.apply(game, domino, e.size_for(domino))
	e.link_n = 1
	outputs[i] = int(game.play_vars.get("last", 0))
	game.fx_step_done()
	await game.ui.pause(0.16)
