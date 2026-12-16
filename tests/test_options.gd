extends "res://tests/harness.gd"
## Tests for the one way of choosing (scripts/options.gd): the spec, the headless answers, the real window by spec, and the effects
## that discard (one screen, tick, Discard). Run:
##   godot --headless -s tests/test_options.gd

const Game = preload("res://scripts/game.gd")
const Options = preload("res://scripts/options.gd")
const NullUI = preload("res://scripts/null_ui.gd")


func _initialize() -> void:
	test_spec()
	test_null_ui()
	await test_window()
	await test_discard_effects()
	finish()


func test_spec() -> void:
	var s := Options.spec("T", "S", [1, 2])
	expect(s.min == 1 and s.max == 1 and s.skip == "" and s.window == "pick" and s.items.size() == 2, "a spec is one choice, no Skip, the pick window by default")
	expect(Options.first([]) == -1 and Options.first([3]) == 3, "no answer is -1")
	expect(Options.items_at(["a", "b", "c"], [2, 2, 9, -1, 0]) == ["c", "a"], "the items of an answer: in order, no repeats, no bad indexes")


func test_null_ui() -> void:
	var ui := NullUI.new()
	var list := ["a", "b", "c"]
	expect(ui.pick("t", "s", list) == 0 and ui.pick_many("t", "s", list, 2) == [0, 1], "no answer queued: the first (the first max ones)")
	ui.picks = [2, -1, [1, 2]]
	expect(ui.pick("t", "s", list) == 2 and ui.pick("t", "s", list, "Skip") == -1, "a queued int is the index, -1 is Skip")
	expect(ui.pick_many("t", "s", list, 3) == [1, 2] and ui.picks.is_empty(), "a queued Array answers a choice of several")
	ui.picks = [1]
	expect(ui.reward("t", "s", ["only"]) == 0 and ui.picks == [1], "a reward window of one card is taken at once, the queue is left alone")
	expect(ui.choose(Options.spec("t", "s", list, 0, 2)) == [0, 1], "choose answers with an Array")


func test_window() -> void:
	var g := Game.new()
	var win = load("res://scenes/choice_window.tscn").instantiate()
	root.add_child(win)
	await process_frame
	var items := [g.make_named("Sword Slash"), g.make_named("Guard"), g.make_named("War Cry")]
	var got := [null]
	win.chosen.connect(func(r): got[0] = r)
	win.ask_spec(g, Options.spec("Pick", "x", items, 1, 1))
	await process_frame
	expect(not win.choose_b.visible and not win.skip_b.visible, "one choice: no Choose button, no Skip")
	win.card_row.get_child(1).pressed.emit()
	await process_frame
	expect(got[0] == 1, "the click is the choice")
	win.ask_spec(g, Options.spec("Pick", "x", items, 0, 1, "Nope"))
	await process_frame
	expect(win.skip_b.visible and win.skip_b.text == "Nope", "min 0: a Skip button with the text of the spec")
	win.skip_b.pressed.emit()
	await process_frame
	win.ask_spec(g, Options.spec("Discard", "x", items, 0, 2, "Discard none", "", "Discard"))
	await process_frame
	expect(win.skip_b.visible and win.skip_b.text == "Discard none" and win.choose_b.visible and win.choose_b.text == "Discard (0/2)", "several: the verb and the Skip text are the spec's")
	win.card_row.get_child(2).pressed.emit()
	win.card_row.get_child(0).pressed.emit()
	win.choose_b.pressed.emit()
	await process_frame
	expect(got[0] == [2, 0], "several answer in the order ticked")
	win.queue_free()


func _hand_game(n: int) -> Game:
	var g := Game.new()
	g.foe = preload("res://scripts/foe.gd").new(1)
	g.hand = []
	for i in n:
		g.hand.append(g.make_named("Guard"))
	g.discard = []
	return g


func test_discard_effects() -> void:
	var Eff = load("res://scripts/effects/effect_discard_pick.gd")
	var e = Eff.new()
	e.setup({"k": "discard_pick", "m": "K", "b": 2})
	var g := _hand_game(4)
	var keep: Array = [g.hand[1], g.hand[3]]
	g.ui.picks = [[0, 2]]
	await e.apply(g, g.hand[0], 0)
	expect(g.hand.size() == 2 and g.hand[0] == keep[0] and g.hand[1] == keep[1] and g.discard.size() == 2, "discard 2 of 4: the two ticked go, one screen")
	var all := _hand_game(2)
	await e.apply(all, all.hand[0], 0)
	expect(all.hand.is_empty() and all.discard.size() == 2, "discard 2 with 2 in hand: nothing to choose, both go")
	var Any = load("res://scripts/effects/effect_discard_any.gd")
	var a = Any.new()
	a.setup({"k": "discAny", "m": "N", "t": 99})
	var h := _hand_game(3)
	h.ui.picks = [[]]
	await a.apply(h, h.hand[0], 0)
	expect(h.hand.size() == 3, "discard any: ticking none discards none")
	h.ui.picks = [[2, 0]]
	await a.apply(h, h.hand[0], 0)
	expect(h.hand.size() == 1 and h.discard.size() == 2, "discard any: the ticked ones go")
	# Brace: discard up to 2, then gain 3 shield for each (two effects chained through what was discarded)
	var Fact = load("res://scripts/effects/effect_factory.gd")
	var brace := _hand_game(4)
	brace.play_vars = {"discarded": 0}
	var up = Fact.make({"k": "discAny", "m": "N", "t": 2})
	var reward = Fact.make({"k": "perDiscard", "m": "K", "a": 0, "b": 3, "o": "shield"})
	brace.ui.picks = [[1, 2]]
	brace.pl.shield = 0
	await up.apply(brace, brace.hand[0], 0)
	await reward.apply(brace, brace.hand[0], 0)
	expect(brace.hand.size() == 2 and brace.pl.shield == 6, "Brace: 2 discarded, 6 shield (the reward counts what the discard did)")
	brace.ui.picks = [[]]
	brace.pl.shield = 0
	brace.play_vars = {"discarded": 0}
	await up.apply(brace, brace.hand[0], 0)
	await reward.apply(brace, brace.hand[0], 0)
	expect(brace.pl.shield == 0, "Brace: discard none, no shield")
