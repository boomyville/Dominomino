extends "res://tests/harness.gd"
## "Draw N, discard one kind of what was drawn" (scripts/effects/effect_draw_discard.gd) and Aggression.

const Game = preload("res://scripts/game.gd")
const FxCursor = preload("res://scripts/anim/fx_cursor.gd")
const Factory = preload("res://scripts/effects/effect_factory.gd")


func _initialize() -> void:
	var g := Game.new()
	g.start_battle()
	g.foe.hp = 100
	g.foe.max_hp = 100
	g.foe.shield = 0
	g.hand.clear()
	g.hand.append(g.make_named("Defend"))        # already held: never touched
	g.stack.clear()
	for n in ["Strike", "Defend", "Strike"]:     # drawn from the end
		g.stack.append(g.make_named(n))
	var d = g.make_named("Aggression")
	var e = d.data.effects[0]
	expect(d.type() == "attack", "Aggression is an attack")
	g.play_vars = {"last": 0}
	await FxCursor.new(g, d).run_rest()
	expect(g.hand.size() == 3, "kept the held domino and the 2 attacks drawn")
	expect(g.discard.size() == 1 and g.discard[0].type() == "skill", "discarded the drawn skill only")
	expect(100 - g.foe.hp == 2 * e.kept_damage, "%d damage for each of 2 attacks (%d dealt)" % [e.kept_damage, 100 - g.foe.hp])
	var table := {"ddAtk": [true, false], "ddSkl": [false, true], "ddNonAtk": [false, true], "ddNonSkl": [true, false]}
	for k in table:
		var x = Factory.make({"k": k, "m": "K", "b": 3})
		expect([x.discards("attack"), x.discards("skill")] == table[k], "%s discards the right kind" % k)
	finish()
