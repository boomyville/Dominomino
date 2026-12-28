extends "res://tests/harness.gd"
## The shake and flash steps (anim/actions.gd, shake.gd, screen_fx.gd) and their fields in the animation studio.
##   godot --headless -s tests/test_screen_fx.gd

const Actions = preload("res://scripts/anim/actions.gd")
const Shake = preload("res://scripts/anim/shake.gd")
const ScreenFx = preload("res://scripts/anim/screen_fx.gd")
const Choreographer = preload("res://scripts/anim/choreographer.gd")


func _initialize() -> void:
	await process_frame
	var s = Shake.new(1.0, 10.0, "x")
	expect(s.at(0.0) == Vector2(10, 0) and s.at(1.0) == Vector2.ZERO and s.at(0.9).length() < 2.0, "a shake dies away")
	expect(Shake.new(1.0, 10.0, "y").at(0.0) == Vector2(0, 10) and Shake.new(1.0, 10.0, 90).at(0.0) == Vector2(0, 10),
			"direction by letter or by degrees")
	expect(ScreenFx.strength("out", 0.0) == 1.0 and ScreenFx.strength("in", 0.0) == 0.0 and ScreenFx.strength("inout", 0.5) == 1.0
			and ScreenFx.strength("out", 1.0) == 0.0, "the three fades")
	for name_ in ["shake", "shake_target", "flash_screen", "flash_target"]:
		expect(Actions.valid_step([name_, {"sec": 0.1}]), name_ + " is a step")

	var studio = load("res://scripts/anim_studio.gd").open_over(self)
	await process_frame
	var chor = studio.stage.chor
	var before := root.global_canvas_transform
	chor.start_screen_step("p", ["shake", {"sec": 0.2, "power": 8, "dir": "x"}])
	await process_frame
	await process_frame
	expect(root.global_canvas_transform != before, "the screen moves")
	await create_timer(0.4).timeout
	expect(root.global_canvas_transform == before, "and comes back")
	chor.start_screen_step("p", ["flash_screen", {"color": "#ff000080", "sec": 0.5}])
	await process_frame
	expect(chor.screen.rect.color.r == 1.0 and chor.screen.rect.color.a > 0.0, "the screen flashes")
	chor.start_screen_step("p", ["flash_target", {"color": "#00ff00"}])
	chor.start_screen_step("p", ["shake_target", {"on": "user"}])
	expect(chor.actors.c.cover_alpha() > 0.0 and chor.actors.p.shake != null and chor.actors.c.shake == null,
			"flash and shake go to the right character")
	chor.start_screen_step("p", ["shake", {"sec": 3}])
	await process_frame
	chor.reset()
	expect(root.global_canvas_transform == before and chor.screen.rect.color.a == 0.0, "reset stops everything")

	# the studio's fields
	for name_ in ["shake", "shake_target", "flash_screen", "flash_target"]:
		studio._select(studio.step_o, name_)
		studio._screen_fields(name_, {})
		studio.wait_s.value = 0
		var step: Array = studio._make_step()
		expect(step[0] == name_ and step[1].get("wait") == 0 and step[1].has("sec"), name_ + " is built from the fields")
		studio.steps = [step]
		studio._fill(0)
		studio._show_step(0)
		expect(studio._make_step(step) == step, name_ + " reads back the same")
	var angled := ["shake", {"sec": 0.5, "power": 6, "dir": 45}]
	studio.steps = [angled]
	studio._show_step(0)
	expect(studio._make_step(angled) == angled and studio.rows.power.visible and not studio.rows.effect.visible
			and not studio.rows.color.visible, "an angle is kept, and only its rows show")
	# every hit of a multi-hit
	expect(Choreographer.repeats("shake") and Choreographer.repeats(["fx", "x"]) and not Choreographer.repeats(["fx", "x", {"on": "user"}])
			and Choreographer.repeats(["fx", "x", {"on": "user", "each_hit": true}])
			and not Choreographer.repeats(["flash_screen", {"each_hit": false}]), "which steps repeat")
	chor.reset()
	chor.strike = "slash"
	for step in [["fx", "Hit1", {"wait": 0}], ["flash_target", {"wait": 0}], ["shake", {"wait": 0}],
			["flash_screen", {"wait": 0, "each_hit": false}], ["fx", "Hit2", {"on": "user", "wait": 0}]]:
		if step[0] == "fx":
			chor.start_fx("p", step)
		else:
			chor.start_screen_step("p", step)
	expect(chor.hit_steps.size() == 3, "three of the five are kept for the next hits")
	for hit in 2:
		chor.fx_list = []
		chor.screen.shake = null
		chor.actors.c.cover_len = 0.0
		await chor.hit_beat(true)
		expect(chor.fx_list.size() == 1 and chor.screen.shake != null and chor.actors.c.cover_len > 0.0 and chor.hit_steps.size() == 3,
				"hit %d plays them again, once" % (hit + 2))
	chor.fx_list = []
	await chor.hit_beat(false)
	expect(chor.fx_list.is_empty(), "nothing after the last hit")
	chor.reset()

	# the enemy's play button
	studio.steps = ["slash", "damage_enemy"]
	studio.playing = false
	await studio.play("c")
	expect(studio.stage.hit_on == "p", "as the enemy it hits the player")

	# the studio's box
	studio._select(studio.step_o, "shake")
	studio._screen_fields("shake", {})
	studio._default_each()
	expect(studio.each_c.button_pressed and not studio._make_step()[1].has("each_hit"), "ticked by default and not written")
	studio.each_c.button_pressed = false
	var once: Array = studio._make_step()
	studio.steps = [once]
	studio.each_c.button_pressed = true
	studio._show_step(0)
	expect(once[1].get("each_hit") == false and not studio.each_c.button_pressed, "unticked is written and read back")
	studio.close()
	await process_frame
	expect(root.global_canvas_transform == before, "closing leaves the screen where it was")
	finish()
