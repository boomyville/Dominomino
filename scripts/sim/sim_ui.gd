extends "res://scripts/null_ui.gd"
## The UI of a simulated run (sim_run.gd). Nobody looks at it. Every question the game asks a player is answered here the way the
## simulated player would answer it: the choice windows, the shop and the events go to sim_policy.gd, and the choices a domino
## asks for in the middle of a battle are the ones the bot has planned (sim_bot.gd).
## It also writes down what the statistics need: the screens that offered new dominoes, and the shops.
## (null_ui.gd keeps a log of everything for the tests. A simulation of thousands of battles must not, so the calls that log
## are overridden here.)

const SimKey = preload("res://scripts/sim/sim_key.gd")

var game = null                # the SimRun this UI belongs to
var policy = null              # sim_policy.gd
var host = null                # the runner: `await host.breathe()` now and then lets the screen draw a frame
var want_reals: Array = []     # in a battle: the dominoes the bot wants for the choices of the domino it is playing (null = any)
var offers: Array = []         # one row per screen that offered NEW dominoes: {src, shown: [titles], taken: [titles], can_skip}
var shops: Array = []          # one row per shop: {offered: [{title, price, afforded}], bought: [titles]}


func reset_run() -> void:
	want_reals = []
	offers = []
	shops = []


## Cut the cycle game <-> ui so both can be freed.
func release() -> void:
	game = null
	policy = null
	host = null


func _choose(spec: Dictionary) -> Array:
	if game == null or policy == null:
		return super._choose(spec)
	var answer: Array = []
	if game.runlog.replaying:
		var e = game.runlog.take("choose")
		answer = game.runlog.ints(e.pick) if e != null else [0]
	elif game.in_battle:
		answer = _choose_in_battle(spec)
	else:
		answer = policy.choose(game, spec)
	game.runlog.add({"t": "choose", "pick": answer.duplicate()})
	if not game.in_battle:
		_note_offer(spec, answer)
	return answer


## Which of the new dominoes of a screen were shown and which were taken.
func _note_offer(spec: Dictionary, answer: Array) -> void:
	var kind := str(spec.get("kind", ""))
	if not (kind in ["domino", "give_domino", "domino_many"]):
		return
	var shown := []
	var taken := []
	for i in spec.items.size():
		shown.append(SimKey.of(spec.items[i]))
	for i in answer:
		if int(i) >= 0 and int(i) < spec.items.size():
			taken.append(SimKey.of(spec.items[int(i)]))
	offers.append({"src": game.where, "shown": shown, "taken": taken, "can_skip": int(spec.min) == 0})


## A domino asked for a choice while it is being played (discard one, take one from the discard pile ...): the one the bot
## planned (it found the item by its place in the real list), else the first. Several: the ones planned, else as few as are needed.
func _choose_in_battle(spec: Dictionary) -> Array:
	var items: Array = spec.items
	if items.is_empty():
		return []
	if int(spec.max) > 1:
		var out := []
		var group = want_reals.pop_front() if not want_reals.is_empty() else null
		var count := mini(maxi(int(spec.min), 0), items.size())
		if group is Array:
			count = clampi(group.size(), count, mini(int(spec.max), items.size()))
			for d in group:
				var at := items.find(d)
				if at >= 0 and not out.has(at) and out.size() < count:
					out.append(at)
		for i in items.size():
			if out.size() < count and not out.has(i):
				out.append(i)
		return out
	if not want_reals.is_empty():
		var wanted = want_reals.pop_front()
		if wanted != null and not (wanted is Array):
			var at := items.find(wanted)
			if at >= 0:
				return [at]
	return [0]


func shop(_game) -> void:
	if game != null and policy != null:
		shops.append(policy.shop(game))


func event(_game, _first: bool = true) -> int:
	if game == null or policy == null:
		return -1
	var o := -1
	if game.runlog.replaying:
		var e = game.runlog.take("event")
		o = int(e.option) if e != null else -1
	else:
		o = policy.event_option(game)
	game.runlog.add({"t": "event", "option": o})
	return o


func card_entered(card, source: String) -> void:
	if game != null:
		game.note_draw(card, source)


## The game waits here between its animations: a good place to let the screen draw (when the simulation runs in the background).
func pause(_sec: float) -> void:
	if host != null:
		await host.breathe()


# ---- what null_ui.gd would keep in lists ----------------------------------------------------------------------------

func float_text(_who: String, _text: String) -> void:
	pass


func toast(_text: String, _kind: String = "info") -> void:
	pass


func hand_full() -> void:
	pass


func swing(_who: String) -> void:
	pass


func hit_taken(_who: String, _taken: int, _absorbed: int) -> void:
	pass


func card_discarded(_card) -> void:
	pass


func show_upgrades(_items: Array, _heading: String = "") -> void:
	pass


func victory(_game, _summary: Dictionary) -> void:
	pass


func intermission(_game) -> void:
	pass


func event_say(_game, _text: String) -> void:
	pass


func event_end(_game) -> void:
	pass


func hit_beat(_more: bool) -> void:
	pass
