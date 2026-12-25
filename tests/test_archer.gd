extends "res://tests/harness.gd"
## The archer dominoes (Shoot, Multi Shot, arrows, Magic Quiver), Sacrifice and the Sacrificial Altar.

const Game = preload("res://scripts/game.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Events = preload("res://scripts/events.gd")


class OrderUi extends "res://scripts/null_ui.gd":
	var order: Array

	func choose(_spec: Dictionary) -> Array:
		order.append("choose")
		return [0]

	func choreograph(_d, cursor) -> void:
		order.append("animate")
		await cursor.run_rest()


func _init() -> void:
	super._init()
	var g = Game.new()
	g.new_game(1)
	g.start_battle()
	g.foe.hp = 500
	g.foe.max_hp = 500
	g.foe.shield = 0

	for title in ["Shoot", "Multi Shot", "Wooden Arrow", "Phantom Arrow", "Magic Quiver"]:
		for i in 200:
			var t := Dominoes.rand_type(g.rng, [], g.player_categories(), "reward")
			if Dominoes.TY[t].n == title:
				expect(false, "%s is not offered to the fighter" % title)
	expect(g.make_named("Phantom Arrow").max_level() == 3, "Phantom Arrow has levels 0 to 3")

	var shoot = g.make_named("Shoot")
	g.hand = [shoot]
	expect(not shoot.data.condition.met(g, 0), "Shoot needs an arrow in hand")
	g.hand = [shoot, g.make_named("Wooden Arrow")]
	expect(shoot.data.condition.met(g, 0), "with an arrow Shoot can be played")
	g.hand = [g.make_named("Wooden Arrow")]
	await shoot.data.effects[0].apply(g, shoot, 1)
	expect(g.foe.hp == 500 - 12 and g.hand.is_empty(), "Shoot: 7 + 5, the arrow is discarded (%d)" % g.foe.hp)
	await shoot.data.effects[0].apply(g, shoot, 1)
	expect(g.foe.hp == 488, "no arrow, no damage")

	g.foe.hp = 500
	var multi = g.make_named("Multi Shot")
	multi.set_level(2)
	g.hand = [g.make_named("Wooden Arrow"), g.make_named("Phantom Arrow")]
	await multi.data.effects[0].apply(g, multi, 8)
	expect(g.foe.hp == 500 - (6 + 5) - (6 + 3), "Multi Shot hits once per arrow (%d)" % g.foe.hp)

	g.hand = [multi]
	expect(not multi.data.condition.met(g, 0), "Multi Shot needs an arrow in hand")
	g.hand = [multi, g.make_named("Phantom Arrow")]
	expect(multi.data.condition.met(g, 0), "with an arrow Multi Shot can be played")

	var quiver = g.make_named("Magic Quiver")
	await quiver.data.effects[0].apply(g, quiver, 6)
	g.hand = []
	g.emit("turn_started", "on_turn_start")
	expect(g.hand.size() == 1 and g.hand[0].data.title == "Phantom Arrow", "the quiver gives an arrow each turn")

	var shooters := 0
	for d in g.data:
		if not d.categories.has("shoot"):
			continue
		shooters += 1
		for level in [0, 1, 2, 3, 4]:
			var x = g.make_named(d.title)
			if level > x.max_level():
				continue
			x.set_level(level)
			g.hand = [x]
			expect(x.data.condition != null and not x.data.condition.met(g, 0), "%s L%d needs an arrow" % [d.title, level])
	expect(shooters == 2, "Shoot and Multi Shot are shoot dominoes")

	g.foe.hp = 500
	g.hand = [g.make_named("Wooden Arrow")]
	await multi.data.effects[0].apply(g, multi, 8)
	expect(g.foe.hp < 500 and g.hand.is_empty(), "with one arrow Multi Shot shoots it")

	# the arrows are asked for before the animation starts
	var order := []
	var ui = OrderUi.new()
	ui.order = order
	var real_ui = g.ui
	g.ui = ui
	g.foe.hp = 500
	g.hand = [g.make_named("Wooden Arrow"), g.make_named("Phantom Arrow")]
	await g.run_fx(g.make_named("Shoot"))
	expect(order == ["choose", "animate"] and g.foe.hp < 500 and g.hand.size() == 1, "Shoot asks first, then animates %s" % [order])
	g.ui = real_ui

	var sac = g.make_named("Sacrifice")
	expect(sac.pips_text() == "?|?" and sac.total() == 0, "Sacrifice is ?|?")

	for node in 12:
		var ev: Dictionary = Events.make(g, "sacrificial_altar", node)
		if node < 2:
			expect(ev.options.size() == 4, "the altar has 4 options")
	finish()
