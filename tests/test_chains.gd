extends "res://tests/harness.gd"
## Chained effects (scripts/effects/link.gd): an effect done "per" something there is now, or "from" what an earlier effect
## produced. Whole dominoes are played through the FxCursor, then the numbers under the hand domino, the text and the damage
## preview are checked against what happened. Run:
##   godot --headless -s tests/test_chains.gd

const Game = preload("res://scripts/game.gd")
const FxCursor = preload("res://scripts/anim/fx_cursor.gd")
const Factory = preload("res://scripts/effects/effect_factory.gd")
const Link = preload("res://scripts/effects/link.gd")


func _initialize() -> void:
	await test_per()
	await test_from_discard()
	await test_from_fury()
	test_text_and_rows()
	await test_targets()
	finish()


func _game(hand: Array = []) -> Game:
	var g := Game.new()
	g.start_battle()
	g.foe.hp = 100
	g.foe.max_hp = 100
	g.foe.shield = 0
	g.hand.clear()
	for t in hand:
		g.hand.append(g.make_named(t))
	return g


func _play(g: Game, d) -> void:
	g.play_vars = {"last": 0}
	await FxCursor.new(g, d).run_rest()


func test_per() -> void:
	# Barge: damage for each shield
	var g := _game(["Guard"])
	var barge = g.make_named("Barge")
	g.pl.shield = 6
	expect(barge.data.effects[0].shown_caption(g, barge) == "6", "Barge shows 6 (the shield) under the domino")
	var hp: int = g.foe.hp
	await _play(g, barge)
	expect(hp - g.foe.hp == 6, "Barge deals 6 for 6 shield")
	# the number of one is in the text, not the total
	expect(barge.data.effects[0].shown_text(g, barge).begins_with("Deal 1 damage for each shield you have"), "Barge text: %s" % barge.data.effects[0].shown_text(g, barge))
	# the preview works on the copies
	var sim := {"pl": g.pl.snapshot(), "foe": g.foe.snapshot()}
	sim.pl.shield = 2
	var before: int = sim.foe.hp
	barge.data.effects[0].preview_linked(g, barge, sim)
	expect(before - sim.foe.hp == 2, "the preview uses the shield of the copy (2)")

	# damage per skill in your hand (Sword Slash is not it, use the catalogue row of that kind)
	var e = Factory.make({"k": "dmg", "m": "K", "a": 0, "b": 2, "per": "hand_skill"})
	g = _game(["Defend", "Defend", "Sword Slash"])
	var host = g.make_named("Guard")
	g.hand.append(host)
	var n := 0
	for d in g.hand:
		if d != host and d.type() == "skill":
			n += 1
	g.play_vars = {"last": 0}
	e.link_n = e.link_playing(g, host, {})
	hp = g.foe.hp
	await e.apply(g, host, 0)
	e.link_n = 1
	expect(n >= 2 and hp - g.foe.hp == 2 * n, "2 damage for each of the %d skills in the hand" % n)

	# Vengeance: Fury for each time you lost HP, not made bigger by Enhance
	g = _game()
	g.history.add("hp_lost", {"who": "p", "amount": 1, "kind": "attack"})
	g.history.add("hp_lost", {"who": "p", "amount": 1, "kind": "self"})
	var v = Factory.make({"k": "fury", "m": "K", "a": 0, "b": 2, "per": "hp_lost"})
	var host2 = g.make_named("Guard")
	var f0: int = g.pl.value("fury")
	g.play_vars = {"last": 0}
	v.link_n = v.link_playing(g, host2, {})
	await v.apply(g, host2, 0)
	v.link_n = 1
	expect(g.pl.value("fury") - f0 == 4, "Fury: 2 for each of the 2 times you lost HP")


func test_from_discard() -> void:
	# Brace: discard up to 2 of your choice, then 3 shield for each
	var g := _game(["Guard", "Guard", "Guard", "Guard"])
	var brace = g.make_named("Brace")
	g.pl.shield = 0
	g.ui.picks = [[1, 2]]
	await _play(g, brace)
	var per: int = brace.data.effects[1].value(0)
	expect(g.hand.size() == 2 and g.pl.shield == 2 * per, "Brace: 2 discarded, %d shield each (%d)" % [per, g.pl.shield])
	g.pl.shield = 0
	g.ui.picks = [[]]
	await _play(g, brace)
	expect(g.pl.shield == 0, "Brace: none discarded, no shield")
	expect(brace.data.effects[1].shown_caption(g, brace) == "", "no number under the domino: what you discard is not known yet")

	# Scrap Shield: discard every attack, shield for each; the hand number is known
	g = _game(["Sword Slash", "Sword Slash", "Defend"])
	var scrap = g.make_named("Scrap Shield")
	scrap.upgrade()
	var attacks := 0
	for d in g.hand:
		if d.type() == "attack":
			attacks += 1
	var per2: int = scrap.data.effects[1].value(0)
	expect(scrap.data.effects[1].shown_caption(g, scrap) == str(per2 * attacks), "Scrap Shield shows %d under the domino" % (per2 * attacks))
	g.pl.shield = 0
	await _play(g, scrap)
	expect(g.pl.shield >= per2 * attacks and g.hand.size() == 3 - attacks, "Scrap Shield: %d attacks gone, %d shield" % [attacks, g.pl.shield])

	# Clean Hands: discard any number, draw and gain energy for each
	g = _game(["Guard", "Guard", "Guard"])
	var ch = g.make_named("Clean Hands")
	ch.upgrade()
	ch.upgrade()
	var en: int = g.energy
	g.ui.picks = [[0, 1]]
	await _play(g, ch)
	expect(g.energy - en == 2 * ch.data.effects[2].value(0), "Clean Hands: energy for each of the 2 discarded")
	g.ui.picks = [[]]
	en = g.energy
	await _play(g, ch)
	expect(g.energy == en, "Clean Hands: discarding none gives nothing")


func test_from_fury() -> void:
	var g := _game(["Guard"])
	var lh = g.make_named("Levelheaded")
	g.pl.add("fury", 4)
	g.pl.shield = 0
	var ms: int = g.pl.max_shield
	var caption: String = lh.data.effects[2].shown_caption(g, lh)
	await _play(g, lh)
	expect(g.pl.shield == 4 and g.pl.max_shield == ms + 4 and g.pl.value("fury") <= 0, "Levelheaded: 4 Fury lost became 4 shield and 4 max shield (%d/%d)" % [g.pl.shield, g.pl.max_shield])
	expect(caption == "4", "and the number under the hand domino said 4")
	# keep it (level 3): the Fury stays
	g = _game(["Guard"])
	lh = g.make_named("Levelheaded")
	lh.upgrade()
	g.pl.add("fury", 4)
	g.pl.shield = 0
	await _play(g, lh)
	expect(g.pl.value("fury") == 4 and g.pl.shield == 4, "Levelheaded, keeping it: the Fury stays, the shield is 4")


func test_text_and_rows() -> void:
	var g := _game()
	var e = Factory.make({"k": "shield", "m": "K", "a": 0, "b": 4, "fr": 0})
	expect(e.link == 0 and e.per == "", "the row key fr is the effect it is chained to")
	expect(Link.knows("fury") and not Link.knows("nonsense"), "the things that can be counted are in link.gd")
	var plain = Factory.make({"k": "shield", "m": "K", "a": 0, "b": 4})
	expect(plain.value(0) == 4 and plain.link_n == 1, "an effect that is not chained is as before")
	expect(g.make_named("Levelheaded").data.effects[0].kind == "loseFury", "Levelheaded starts with the lose_fury effect")


## The selection + action effects (effect_targets.gd): the same pick for every action.
func test_targets() -> void:
	var g := _game(["Guard", "Guard", "Guard", "Guard"])
	var e = Factory.make({"k": "uptick", "pick": "random", "n": 3, "m": "K", "b": 1})
	var before := 0
	for d in g.hand:
		before += d.a + d.b
	await e.apply(g, null, 0)
	var after := 0
	for d in g.hand:
		after += d.a + d.b
	expect(after - before >= 2 and after - before <= 6, "uptick 3 random dominoes raises pips")
	var m = Factory.make({"k": "mark", "pick": "random", "n": 2, "mk": "burned", "m": "K", "b": 2})
	var g2 := _game(["Guard", "Guard", "Guard"])
	await m.apply(g2, null, 0)
	var marked := 0
	for d in g2.hand:
		if d.mark == "burned":
			marked += 1
	expect(marked == 2, "mark 2 random dominoes burned")
	await m.apply(g2, null, 0)
	marked = 0
	for d in g2.hand:
		if d.mark == "burned":
			marked += 1
	expect(marked == 3, "a second mark skips the dominoes that are already marked")
	var dis = Factory.make({"k": "discard", "pick": "random", "n": 2})
	var g3 := _game(["Guard", "Guard", "Guard"])
	g3.play_vars = {"last": 0}
	await dis.apply(g3, null, 0)
	expect(g3.hand.size() == 1 and g3.discard.size() == 2 and g3.play_vars["last"] == 2, "discard 2 random produces 2")
	var up = Factory.make({"k": "upgrade", "pick": "all"})
	expect(up.text(g3, 0).begins_with("Upgrade every other domino"), "upgrade all text")
