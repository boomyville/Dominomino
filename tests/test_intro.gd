extends "res://tests/harness.gd"
## The opening of a battle (main.gd battle_intro). Run:
##   godot --headless -s tests/test_intro.gd

const Settings = preload("res://scripts/settings.gd")
const BoardReveal = preload("res://scripts/anim/board_reveal.gd")
const Game = preload("res://scripts/game.gd")


func test_reveal() -> void:
	var all_ok := true
	for s in 20:
		var r = BoardReveal.new(Game.N, Game.CH, Game.CHAR_SIZE, [Vector2(0, 0)], [Vector2(1, 1), Vector2(15, 15)], s)
		if r.born.size() != Game.N * Game.N or r.branch.size() < 40:
			all_ok = false
		for c in r.parent:
			var p: Vector2 = r.parent[c]
			if c.distance_to(p) != 1.0 or r.born[c] < r.born[p] or r.side[c] != r.side[p]:
				all_ok = false
		if r.tiles_at <= BoardReveal.GROW_SEC or r.fx_at[Vector2(1, 1)] <= r.tiles_alpha(0.0) + r.tiles_at:
			all_ok = false
	expect(all_ok, "every square grows from its neighbour, then the conditional tiles, then the effect tiles (20 seeds)")


func _initialize() -> void:
	test_reveal()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var g = main.game
	var hud = main.hud
	var old_speed: String = Settings.anim_speed
	Settings.anim_speed = "medium"
	hud.hide_title()

	g._begin_battle(true)          # not awaited: the opening is looked at while it plays
	expect(main.intro and not main.intro_floor and g.busy == 1, "a battle opens with the board hidden and nothing playable")
	expect(main.chor.actors.p.offset.x > 0.0 and main.chor.actors.c.offset.x < 0.0, "you start to the right, the enemy to the left")
	expect(not hud.tray.visible and not hud.enemy_tag.visible and not hud.settings_b.visible, "the battle's parts of the screen are hidden")
	var limit := Time.get_ticks_msec() + 10000
	while not main.intro_floor and Time.get_ticks_msec() < limit:
		await process_frame
	expect(main.chor.actors.p.offset == Vector2.ZERO and main.chor.actors.c.offset == Vector2.ZERO, "their squares show once both have arrived")
	expect(hud._banner != null and hud._banner.get_child(0).text == "%s appeared!" % g.foe.title, "the enemy is named")
	while main.reveal == null and main.intro and Time.get_ticks_msec() < limit:
		await process_frame
	expect(main.intro and main.reveal != null and hud._banner == null, "then the board grows out of their squares")
	while main.intro and Time.get_ticks_msec() < limit:
		await process_frame
	await process_frame
	expect(not main.intro and g.busy == 0 and hud._banner == null, "then the board is there and you can play")
	expect(hud.tray.visible and hud.enemy_tag.visible and hud.settings_b.visible, "and so is the rest of the screen")

	main._on_restart_battle()      # not awaited either
	expect(main.intro and g.busy == 1 and main.chor.actors.p.offset.x > 0.0, "restarting the battle plays the opening again")
	limit = Time.get_ticks_msec() + 10000
	while main.intro and Time.get_ticks_msec() < limit:
		await process_frame
	await process_frame
	expect(not main.intro and g.busy == 0 and hud.tray.visible, "and then you can play")

	Settings.anim_speed = "instant"
	main._on_restart_battle()
	expect(not main.intro and g.busy == 0, "instant speed restarts at once")
	g._begin_battle()
	expect(not main.intro and g.busy == 0, "instant speed has no opening")
	Settings.anim_speed = old_speed
	finish()
