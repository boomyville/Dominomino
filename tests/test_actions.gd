extends "res://tests/harness.gd"
## Tests for the action sequences, the play queue, the effect cursors and the hit hooks. Run:
##   godot --headless -s tests/test_actions.gd
## Exits with the number of failures.

const Game = preload("res://scripts/game.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Domino = preload("res://scripts/domino.gd")
const Actions = preload("res://scripts/anim/actions.gd")
const FxCursor = preload("res://scripts/anim/fx_cursor.gd")
const ActCursor = preload("res://scripts/anim/act_cursor.gd")
const AnimSprite = preload("res://scripts/anim/anim_sprite.gd")
const Actor = preload("res://scripts/anim/actor.gd")
const Choreographer = preload("res://scripts/anim/choreographer.gd")
const FxLibrary = preload("res://scripts/anim/fx_library.gd")
const Settings = preload("res://scripts/settings.gd")
const SpriteDefs = preload("res://scripts/anim/sprite_defs.gd")
const DamageCmd = preload("res://scripts/cmd/damage_cmd.gd")

var cat: Array = Dominoes.build()


## A UI whose animation waits until the test says `release`, so a test can play dominoes while another one is "animating".
class GateUI extends "res://scripts/null_ui.gd":
	signal release
	var order: Array = []

	func choreograph(d, cursor) -> void:
		order.append("start " + d.data.title)
		await release
		await cursor.run_rest()
		order.append("end " + d.data.title)


func ti(name: String) -> int:
	for i in cat.size():
		if cat[i].title == name:
			return i
	return -1


func dom(name: String, a: int, b: int):
	return Domino.new(cat[ti(name)], a, b)


func find_spot(g: Game, a: int, b: int):
	for r in 4:
		var dm := Game.dims(r)
		for x in range(0, Game.N - int(dm.x) + 1):
			for y in range(0, Game.N - int(dm.y) + 1):
				if g.check({"x": x, "y": y, "rot": r, "a": a, "b": b}).ok:
					return {"x": x, "y": y, "rot": r}
	return null


## The move that plays the hand domino i at the first legal spot.
func move_for(g: Game, i: int) -> Dictionary:
	var d = g.hand[i]
	var sp = find_spot(g, d.a, d.b)
	return {"x": sp.x, "y": sp.y, "rot": sp.rot, "a": d.a, "b": d.b, "i": i}


func _initialize() -> void:
	Game.starter_gear = false
	test_sequences()
	test_sprites()
	test_fx()
	await test_moves()
	await test_cursors()
	await test_hits()
	await test_queue()
	await test_queued_end_turn()
	finish()


## The domino of this name without the animation of its row.
func _bare(name: String):
	var d = Dominoes.build()[ti(name)]
	d.row.erase("anim")
	d.row.erase("quick")
	return d


func test_sequences() -> void:
	var slash = cat[ti("Slash")]
	# which effect and tint Slash uses is picked in the animation studio, so only the shape of its sequence is checked
	var own: Array = Actions.for_domino(slash, false)
	expect(own.map(func(s): return Actions.step_name(s)) == ["move_to_enemy", "slash", "fx", "damage_enemy", "return_to_base"],
			"Slash spells out its own sequence: move, slash, its effect animation, damage, return")
	expect(Actions.for_domino(slash, true) == ["slash"], "Slash's quick sequence is just [slash]")
	# the dominoes of dominoes.json name templates (tests/test_templates.gd); without an animation the effects decide
	var fang = _bare("Twin Strike")
	expect(Actions.for_domino(fang, false) == Actions.ATTACK and Actions.for_domino(fang, true) == Actions.ATTACK_QUICK,
			"an attack without its own sequence gets the default attack")
	var guard = _bare("Guard")
	expect(Actions.for_domino(guard, false) == Actions.SKILL and Actions.for_domino(guard, true) == Actions.SKILL_QUICK,
			"a skill gets cast and then its effects")
	var maker = null
	for d in cat:
		if d.has_effect("addhand") and not d.has_attack():
			maker = _bare(d.title)
			break
	expect(maker != null and Actions.for_domino(maker, false) == Actions.SUMMON,
			"a domino that makes dominoes summons, holds the last frame, then casts")
	expect(Actions.SUMMON.has(["hold", 30]) and Actions.SUMMON.find("summon") < Actions.SUMMON.find("cast"),
			"the summon sequence holds the last frame for 30 frames before the cast")
	expect(Actions.for_foe("atk", false) == Actions.FOE_ATTACK and Actions.for_foe("blk", false) == Actions.SKILL
			and Actions.for_foe("mill", false) == Actions.SUMMON, "enemy actions: attack, block, summon")

	var bad := []
	for d in cat:
		for quick in [false, true]:
			for step in Actions.for_domino(d, quick):
				if not Actions.valid_step(step):
					bad.append("%s: %s" % [d.title, str(step)])
	for k in ["atk", "lifeatk", "blk", "discH", "mill", "junk"]:
		for step in Actions.for_foe(k, false):
			if not Actions.valid_step(step):
				bad.append("%s: %s" % [k, str(step)])
	expect(bad.is_empty(), "every step of every sequence is a known step " + str(bad))
	expect(Actions.step_name(["jump", 60]) == "jump" and Actions.step_arg(["jump", 60]) == 60
			and Actions.step_name("slash") == "slash" and Actions.step_arg("slash") == null,
			"a step is a name or [name, number]")
	expect(Actions.number(null, 7.0) == 7.0 and Actions.number(60, 7.0) == 60.0, "a missing number takes the default")
	# a level of a domino keeps its sequence
	var lv2 = cat[ti("Slash")].at_level(2)
	expect(Actions.for_domino(lv2, false) == Actions.for_domino(slash, false), "an upgraded Slash keeps its sequence")


func test_sprites() -> void:
	var enemy = AnimSprite.new("c", null)
	var player = AnimSprite.new("p", null)
	expect(enemy.playable("slash") and enemy.playable("damage"), "the enemy always has slash and damage (acted out without art)")
	if not enemy.has_frames("cast"):
		expect(not enemy.playable("cast") and not enemy.playable("summon") and not enemy.playable("jump") and not enemy.playable("lunge"),
				"the enemy's optional poses are skipped without art")
	expect(player.playable("cast") and player.playable("summon") and player.playable("jump"), "the player acts out every pose")
	expect(enemy.height == 40.0 or enemy.frames_res != null, "no image at all: a default height for the HP tag")
	expect(player.has_frames("slash") or is_equal_approx(player.length("slash"), SpriteDefs.POSE.slash.sec),
			"a pose without an animation lasts its default time")
	var actor = Actor.new("c", null)
	expect(actor.sprite.has_frames("cast") or actor.begin("cast", 1.0) == -1.0, "starting a skipped pose says so")
	var player_actor = Actor.new("p", null)
	expect(is_equal_approx(player_actor.begin("slash", 2.0), player_actor.sprite.length("slash") * 2.0), "a slower animation speed takes longer")
	expect(player_actor.pose == "slash" and player_actor.is_active(), "the pose is set and the actor is busy")
	player_actor.reset()
	expect(player_actor.pose == "idle" and not player_actor.is_active(), "reset puts it back at its spot")

	# SpriteFrames made in the editor: every animation is a pose
	var img := Image.create(10, 20, false, Image.FORMAT_RGBA8)
	var tex := []
	for i in 5:
		tex.append(ImageTexture.create_from_image(img))
	var sf := SpriteFrames.new()
	sf.add_animation("idle")
	sf.add_frame("idle", tex[0])
	sf.set_animation_loop("idle", true)
	sf.add_animation("slash")
	sf.add_frame("slash", tex[1])
	sf.add_frame("slash", tex[2])
	sf.add_frame("slash", tex[3], 2.0)          # this frame lasts twice as long
	sf.set_animation_speed("slash", 10.0)
	sf.set_animation_loop("slash", false)
	var spr = AnimSprite.new("c", null)
	spr.use_frames(sf, Vector2(0, 4), true, false, -1.0)
	expect(spr.has_frames("slash") and not spr.has_frames("cast") and spr.playable("slash") and not spr.playable("cast"),
			"an animation of the SpriteFrames is a pose, the enemy skips the ones it has no animation for")
	expect(is_equal_approx(spr.length("slash"), 0.4), "length = the frames' durations (1 + 1 + 2) at the animation's FPS (10)")
	expect(spr.frame_texture("slash", 0.0) == tex[1] and spr.frame_texture("slash", 0.15) == tex[2]
			and spr.frame_texture("slash", 0.3) == tex[3] and spr.frame_texture("slash", 99.0) == tex[3],
			"the frame follows the time and a pose that does not loop stays on its last frame")
	expect(spr.frame_texture("cast", 0.5) == tex[0], "a pose without an animation shows the idle frame")
	var rect: Rect2 = spr.frame_rect(tex[0])
	expect(rect.position == Vector2(-5, -6) and rect.size == Vector2(10, 20), "the frame is centred on the offset, relative to the feet")
	expect(spr.height == 8.0, "the HP tag height defaults to the top of the idle frame (at least 8)")
	spr.use_frames(sf, Vector2(0, 4), true, false, 52.0)
	expect(spr.height == 52.0, "a height set in the scene's metadata wins")
	var looped = AnimSprite.new("p", null)
	var sf2 := SpriteFrames.new()
	sf2.add_animation("idle")
	sf2.add_frame("idle", tex[0])
	sf2.add_frame("idle", tex[4])
	sf2.set_animation_speed("idle", 10.0)
	sf2.set_animation_loop("idle", true)
	looped.use_frames(sf2, Vector2.ZERO, true, false, -1.0)
	expect(looped.frame_texture("idle", 0.05) == tex[0] and looped.frame_texture("idle", 0.15) == tex[4]
			and looped.frame_texture("idle", 0.25) == tex[0], "a looping animation repeats")
	expect(SpriteDefs.DEFS.p.shift.y < 0.0 and SpriteDefs.DEFS.c.shift.y > 0.0,
			"the player is drawn up and the enemy down from their bases")
	expect(player.shift == SpriteDefs.DEFS.p.shift and enemy.shift == SpriteDefs.DEFS.c.shift, "a sprite carries its side's shift")
	expect(SpriteDefs.enemy_scene_path("Gruff Hare") == "res://scenes/sprites/enemies/gruff_hare.tscn"
			and SpriteDefs.enemy_scene_path("Hare Lord 6") == "res://scenes/sprites/enemies/hare_lord_6.tscn",
			"an enemy's own scene is named after it")
	expect(SpriteDefs.enemy_scene("No Such Enemy") == "", "an enemy without a scene of its own uses the shared one")
	var ids := {}
	for side in SpriteDefs.DEFS:
		ids[side] = SpriteDefs.DEFS[side].scene.begins_with("res://scenes/sprites/")
	expect(ids.p and ids.c, "the characters' scenes live in scenes/sprites")


## A stand-in for main.gd: all the Choreographer needs to start an effect animation.
class FakeHost:
	var time_scale := 1.0

	func char_center(who: String) -> Vector2:
		return Vector2(100.0, 100.0) if who == "p" else Vector2.ZERO

	func pause(_sec: float) -> void:
		pass


func test_fx() -> void:
	var step := ["fx", "slash_hit", {"wait": 8}]
	expect(Actions.valid_step(step) and Actions.step_name(step) == "fx" and Actions.step_arg(step) == "slash_hit"
			and Actions.step_opts(step) == {"wait": 8} and Actions.step_opts("slash") == {} and Actions.step_opts(["fx", "x"]) == {},
			"an fx step is [fx, name, {options}], the options are optional")

	# the library: which animation, how long, which frame, colors
	var sf := SpriteFrames.new()
	expect(FxLibrary.anim_name(sf) == "" and FxLibrary.anim_name(null) == "", "an effect without frames has no animation to play (a plain shape is drawn)")
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	var t1 := ImageTexture.create_from_image(img)
	var t2 := ImageTexture.create_from_image(img)
	sf.add_animation("boom")
	sf.set_animation_speed("boom", 10.0)
	sf.add_frame("boom", t1)
	sf.add_frame("boom", t2)
	expect(FxLibrary.anim_name(sf) == "boom", "without a play animation the first one with frames plays")
	sf.add_animation("play")
	sf.add_frame("play", t1)
	expect(FxLibrary.anim_name(sf) == "play", "an animation called play is the one that plays")
	expect(is_equal_approx(FxLibrary.length(sf, "boom"), 0.2), "two frames at 10 fps take 0.2 s")
	expect(FxLibrary.frame_at(sf, "boom", 0.05) == t1 and FxLibrary.frame_at(sf, "boom", 0.15) == t2
			and FxLibrary.frame_at(sf, "boom", 5.0) == t2, "the frame follows the time and stays on the last one")
	expect(FxLibrary.color_of("#ff0000") == Color(1.0, 0.0, 0.0) and FxLibrary.color_of([0.0, 0.0, 1.0]) == Color(0.0, 0.0, 1.0)
			and FxLibrary.color_of(Color.GREEN) == Color.GREEN, "a tint can be a hex string, a list or a Color")
	expect(FxLibrary.vector_of([3, 4]) == Vector2(3.0, 4.0) and FxLibrary.vector_of(null) == Vector2.ZERO, "an offset is a list [x, y]")
	expect(FxLibrary.frames("Strike1") != null and FxLibrary.frames("explosion") != null, "the strike effect and the explosion template are in scenes/fx")
	expect(FxLibrary.frames("no_such_effect") == null and FxLibrary.kind("slash_hit") == "slash" and FxLibrary.kind("explosion") == "burst"
			and FxLibrary.kind("whatever") == "ring", "an effect without a file is a plain shape")

	# the choreographer starts it on the right character
	var chor := Choreographer.new()
	chor.host = FakeHost.new()
	chor.setup(null, null)
	var wait: float = chor.start_fx("p", ["fx", "slash_hit", {"wait": 8, "tint": "#ff9090"}])
	expect(is_equal_approx(wait, 8.0 / 60.0), "wait: 8 waits 8 frames")
	expect(chor.fx_list.size() == 1 and chor.fx_list[0].actor == chor.actors.c, "an effect plays on the target (the enemy) by default")
	expect(chor.actors.c.flash_len > 0.0 and chor.actors.p.flash_len == 0.0, "the tint flashes the character the effect is on")
	expect(chor.hit_steps.size() == 1, "the effect is remembered so a multi-hit plays it again")
	chor.reset()
	expect(chor.fx_list.is_empty() and chor.hit_steps.is_empty() and chor.actors.c.flash_len == 0.0, "a reset ends the effects")
	wait = chor.start_fx("p", ["fx", "slash_hit", {"on": "user", "wait": false}])
	expect(wait == 0.0 and chor.fx_list[0].actor == chor.actors.p and chor.hit_steps.is_empty(), "on: user plays on the one whose sequence it is, wait: false does not wait")
	wait = chor.start_fx("c", ["fx", "explosion"])
	expect(chor.fx_list[1].actor == chor.actors.p and is_equal_approx(wait, chor.fx_list[1].length_real()),
			"for an enemy the target is the player, and the step waits for the whole animation")
	chor.reset()
	wait = chor.start_fx("p", ["fx", "", {"tint": "red", "tint_sec": 0.5}])
	expect(chor.fx_list.is_empty() and is_equal_approx(wait, 0.5) and chor.actors.c.flash_len > 0.0, "an fx step without a name only flashes")
	chor.host.time_scale = 2.0
	chor.reset()
	wait = chor.start_fx("p", ["fx", "slash_hit", {"wait": 6}])
	expect(is_equal_approx(wait, 12.0 / 60.0) and is_equal_approx(chor.fx_list[0].length_real(), chor.fx_list[0].length * 2.0),
			"a slower animation speed makes effects and waits longer")
	var old_speed := Settings.anim_speed
	Settings.anim_speed = "instant"
	expect(chor.start_fx("p", step) == -1.0, "animation speed Instant plays no effect animations")
	Settings.anim_speed = old_speed
	chor.free()


## Stands in for a domino's effects and writes down where everybody is when the sequence asks for the damage.
class Probe:
	var chor
	var seen := []

	func run_attack() -> void:
		seen.append({"c_off": chor.actors.c.offset, "c_lift": chor.actors.c.lift, "p_off": chor.actors.p.offset})

	func run_rest() -> void:
		pass


func near(a: Vector2, b: Vector2) -> bool:
	return (a - b).length() < 0.1


## Moving the target: push, lift, move, target_to_base, and the options every move takes. (The player's base is at (100, 100) and
## the enemy's at (0, 0) here, so pushing the enemy back is toward (-1, -1).)
func test_moves() -> void:
	var step := ["target_to_base", {"sec": 0.3}]
	expect(Actions.valid_step(step) and Actions.step_opts(step) == {"sec": 0.3} and Actions.step_arg(step) == null,
			"a step without a number can have its options second")
	for n in ["push", "knockback", "lift", "move", "target_to_base"]:
		expect(Actions.valid_step(n), n + " is a known step")
	var chor := Choreographer.new()
	chor.host = FakeHost.new()
	root.add_child(chor)
	chor.setup(null, null)
	expect(is_equal_approx(chor._dur(100.0, 0.2, {}), 0.2) and is_equal_approx(chor._dur(100.0, 0.2, {"sec": 0.3}), 0.3)
			and is_equal_approx(chor._dur(100.0, 0.2, {"speed": 200.0}), 0.5), "a move takes its sec, or distance / speed, or the default")

	var probe := Probe.new()
	probe.chor = chor
	await chor.perform("p", [["push", 20, {"sec": 0.01}], "damage_enemy"], probe)
	var dir := Vector2(-1.0, -1.0).normalized()
	expect(near(probe.seen[0].c_off, dir * 20.0) and probe.seen[0].p_off == Vector2.ZERO, "push moves the target back, away from the user")
	expect(chor.actors.c.offset == Vector2.ZERO and chor.actors.c.lift == 0.0, "the target is back at its base when the sequence ends")

	probe.seen = []
	await chor.perform("p", [["push", 20, {"sec": 0.01, "times": 3}], "damage_enemy"], probe)
	expect(near(probe.seen[0].c_off, dir * 60.0), "times: 3 pushes three times")

	probe.seen = []
	await chor.perform("p", [["lift", 40, {"sec": 0.01}], "damage_enemy"], probe)
	expect(is_equal_approx(probe.seen[0].c_lift, 40.0) and chor.actors.c.lift == 0.0, "lift raises the target, and it comes down at the end")

	probe.seen = []
	await chor.perform("p", [["push", 20, {"sec": 0.01}], ["target_to_base", {"sec": 0.01}], "damage_enemy"], probe)
	expect(probe.seen[0].c_off == Vector2.ZERO, "target_to_base brings the target back in the middle of a sequence")

	probe.seen = []
	await chor.perform("p", [["push", 20, {"sec": 0.3, "wait": false}], "damage_enemy"], probe)
	expect(probe.seen[0].c_off.length() < 20.0 and chor.actors.c.offset == Vector2.ZERO,
			"wait: false starts the next step at once, and the sequence still waits for the move before it ends")

	probe.seen = []
	await chor.perform("p", [["push", 10, {"on": "user", "sec": 0.01}], "damage_enemy"], probe)
	expect(near(probe.seen[0].p_off, Vector2(1.0, 1.0).normalized() * 10.0) and probe.seen[0].c_off == Vector2.ZERO,
			"on: user pushes the user back, away from the target")

	probe.seen = []
	await chor.perform("p", [["move", [10, -6], {"sec": 0.01}], "damage_enemy"], probe)
	expect(near(probe.seen[0].p_off, Vector2(10.0, -6.0)), "move puts the user at [x, y] from its base")
	chor.free()


func test_cursors() -> void:
	var g := Game.new()
	g.foe.hp = 200
	var d = dom("All Out Attack", 2, 1)        # damage, then Impair on yourself
	var cur := FxCursor.new(g, d)
	await cur.run_attack()
	expect(g.foe.hp < 200 and g.pl.value("fury") == 0 and cur.next == 1 and not cur.finished(),
			"run_attack runs up to and including the attack, and stops")
	await cur.run_rest()
	expect(g.pl.value("fury") < 0 and cur.finished(), "run_rest runs what is left")
	await cur.run_rest()
	expect(g.pl.value("fury") < 0, "nothing runs twice")

	g = Game.new()
	g.foe.hp = 200
	await g.run_fx(dom("All Out Attack", 2, 1))
	expect(g.foe.hp < 200 and g.pl.value("fury") < 0, "run_fx without a real ui still runs every effect")

	g = Game.new()
	g.foe.hp = 1
	var killer := FxCursor.new(g, dom("All Out Attack", 2, 1))
	await killer.run_attack()
	await killer.run_rest()
	expect(g.foe.hp <= 0 and g.pl.value("fury") == 0, "a domino stops when the enemy is dead, as before")

	var count := [0]
	var act := ActCursor.new(func(): count[0] += 1)
	await act.run_attack()
	await act.run_rest()
	expect(count[0] == 1 and act.finished(), "an enemy action runs once, whichever step asks for it")


func test_hits() -> void:
	var g := Game.new()
	g.foe.hp = 200
	await g.run_fx(dom("Twin Strike", 3, 1))
	var ui = g.ui
	expect(ui.hits.size() == 2 and ui.hits.all(func(h): return h.who == "c" and h.taken > 0),
			"a double hit tells the ui about two hits on the enemy")
	g.pl.shield = 0
	ui.hits.clear()
	var before: int = g.pl.hp
	DamageCmd.deal(g, g.foe, g.pl, 4)
	expect(ui.hits.size() == 1 and ui.hits[0].who == "p" and ui.hits[0].taken == 4 and g.pl.hp == before - 4,
			"damage to the player is a hit on the player")
	ui.hits.clear()
	DamageCmd.deal(g, g.pl, g.foe, 3, true)
	expect(ui.hits.is_empty(), "a preview (silent) hit is not shown")


func test_queue() -> void:
	var g := Game.new()
	var ui := GateUI.new()
	g.ui = ui
	g.foe.hp = 200
	g.energy = 30
	g.hand = [dom("Slash", 3, 6), dom("Spare Parts", 3, 3)]
	var energy0 := g.energy
	g.play_domino(move_for(g, 0))                 # waits at the gate in its animation
	expect(g.busy == 2 and g.play_queue.size() == 1 and g.placed.size() == 1 and g.hand.size() == 1,
			"a played domino is placed and leaves the hand at once")
	expect(g.foe.hp == 200 and ui.order == ["start Slash"], "...but its effects wait for its animation")
	expect(g.can_queue(), "the player can keep playing while it resolves")

	var second := move_for(g, 0)
	var second_cost: int = g.check(second).cost    # a half that matches the Slash next to it is free
	g.play_domino(second)                         # joins the queue and returns at once
	expect(g.play_queue.size() == 2 and g.placed.size() == 2 and g.hand.is_empty(), "a second domino joins the queue, already on the board")
	expect(g.energy == energy0 - 9 - second_cost and second_cost > 0, "both dominoes are paid for when they are played")
	expect(g.pl.shield == 0 and ui.order == ["start Slash"], "the second one's effects wait for the first")

	var conditional = null
	for d in cat:
		if d.condition != null and d.rarity != "g":
			conditional = d
			break
	g.hand.append(Domino.new(conditional, 3, 3))
	expect(g.queue_block(g.hand[0]) == "Wait for your last domino"
			and g.check_p({"x": 0, "y": 0, "rot": 0, "a": 3, "b": 3, "i": 0}).why == "Wait for your last domino"
			and not g.can_play(0), "a domino with a play condition waits for the queue")
	g.hand.clear()

	ui.release.emit()                             # the Slash animation ends: its damage lands, Iron Guard starts
	expect(g.foe.hp < 200 and g.pl.shield == 0 and g.play_queue.size() == 1 and g.busy == 2
			and ui.order == ["start Slash", "end Slash", "start Spare Parts"], "the first domino resolves, then the second one starts")
	ui.release.emit()
	expect(g.pl.shield > 0 and g.play_queue.is_empty() and g.busy == 0 and ui.order.size() == 4
			and ui.order[3] == "end Spare Parts", "the second resolves and the queue is done")
	expect(ui.hits.size() == 1 and ui.hits[0].who == "c", "only the Slash hit the enemy")


func test_queued_end_turn() -> void:
	var g := Game.new()
	var ui := GateUI.new()
	g.ui = ui
	g.foe.hp = 200
	g.energy = 30
	g.hand = [dom("Slash", 3, 6)]
	var turn0: int = g.history.turn
	g.play_domino(move_for(g, 0))
	g.end_turn()
	expect(g.end_turn_requested and g.busy == 2 and not g.can_queue() and g.history.turn == turn0,
			"End turn while a domino resolves is remembered, and the turn does not end yet")
	ui.release.emit()
	expect(not g.end_turn_requested and g.busy == 0 and g.history.turn == turn0 + 1,
			"the turn ends when the queue is done")

	# the battle can end in the middle of the queue: what is left of it is dropped
	g = Game.new()
	ui = GateUI.new()
	g.ui = ui
	g.foe.hp = 1
	g.energy = 30
	g.relic_chance = 0.0
	g.hand = [dom("Slash", 3, 6), dom("Spare Parts", 3, 3)]
	g.play_domino(move_for(g, 0))
	g.play_domino(move_for(g, 0))
	expect(g.play_queue.size() == 2, "two plays are waiting")
	ui.release.emit()
	expect(g.battle_no == 2 and g.play_queue.is_empty() and g.busy == 0, "victory drops the plays that were still waiting")
