extends SceneTree
## Animation templates (data/animation_templates.json, anim/templates.gd), the stage steps they use and their fields in
## the animation studio.

const FxLibrary = preload("res://scripts/anim/fx_library.gd")
const Fx = preload("res://scripts/anim/fx.gd")
const Actor = preload("res://scripts/anim/actor.gd")
const Templates = preload("res://scripts/anim/templates.gd")
const Actions = preload("res://scripts/anim/actions.gd")
const Choreographer = preload("res://scripts/anim/choreographer.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const Dominoes = preload("res://scripts/dominoes.gd")

var checks := 0
var fails := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _init() -> void:
	_run()


func _names(steps: Array) -> Array:
	return steps.map(func(s): return Actions.step_name(s))


func _run() -> void:
	await process_frame
	test_fill()
	test_catalogue()
	test_placing()
	await test_stage()
	await test_studio()
	print("CHECKS: %d, FAILS: %d" % [checks, fails])
	quit(1 if fails > 0 else 0)


func test_fill() -> void:
	for id in Templates.all():
		var t: Dictionary = Templates.all()[id]
		var keys: Array = t.params.map(func(p): return p.key)
		expect(t.params.all(func(p): return Templates.TYPES.has(p.type)), id + ": every blank has a known type")
		for quick in [false, true]:
			var steps := Templates.steps_of({"template": id}, quick)
			expect(not steps.is_empty() and steps.all(func(s): return Actions.valid_step(s)), id + ": fills in to known steps")
			expect(not str(steps).contains("$"), id + ": no blank is left")
		for m in RegEx.create_from_string("\\$(\\w+)").search_all(str(t.steps) + str(t.quick)):
			expect(keys.has(m.get_string(1)), id + ": $" + m.get_string(1) + " is a param")
	var empty := Templates.steps_of({"template": "melee"})
	expect(not _names(empty).has("fx"), "an effect step without an effect or a tint is left out")
	var tinted := Templates.steps_of({"template": "melee", "tint": "#ff0000"})
	expect(_names(tinted).has("fx") and Actions.step_opts(tinted[_names(tinted).find("fx")]).tint == "#ff0000", "a tint alone still flashes")
	var full := Templates.steps_of({"template": "melee_knockback", "hit": "Slash1", "distance": 30})
	expect(Actions.step_arg(full[_names(full).find("fx")]) == "Slash1" and Actions.step_arg(full[_names(full).find("push")]) == 30
			and not Actions.step_opts(full[_names(full).find("fx")]).has("tint"), "the blanks are filled, an empty tint is left out")
	expect(Actions.step_opts(Templates.steps_of({"template": "spell", "fx": "Slash1"})[1]).on == "user"
			and Actions.step_opts(Templates.steps_of({"template": "spell", "fx": "Slash1", "on": "target"})[1]).on == "target",
			"a spell's effect plays on the user unless it says target")
	expect(Templates.errors({"template": "nope"}).size() == 1 and Templates.errors({"template": "melee", "nope": 1}).size() == 1
			and Templates.errors({"template": "melee_knockback", "distance": "far"}).size() == 1
			and Templates.errors({"template": "melee", "hit": "Slash1"}).is_empty(), "a wrong reference is reported")


func test_catalogue() -> void:
	var rows := DominoSchema.load_rows(DominoSchema.CATALOGUE_FILE)
	var wrong := rows.filter(func(r): return not Templates.is_ref(r.get("animation")) or not Templates.errors(r.animation).is_empty())
	expect(wrong.is_empty(), "every domino of dominoes.json names a good template: %s" % str(wrong.map(func(r): return r.name)))


func test_placing() -> void:
	var path := "user://placing_test.tres"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[gd_resource type=\"SpriteFrames\" format=3]\n\n[resource]\nanimations = []\n")
	file.close()
	var gallery = load("res://scripts/fx_gallery.gd")
	var read := func() -> Dictionary:
		return FxLibrary.placing(ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE))
	expect(read.call() == {"at": "center", "y": 0.0, "flip": false}, "an effect plays at the center unless it says")
	expect(gallery.save_placing(path, "bottom", -30.0, true) == "" and read.call() == {"at": "bottom", "y": -30.0, "flip": true},
			"its placing is written into its file")
	gallery.save_placing(path, "top", 0.0, false)
	expect(read.call() == {"at": "top", "y": 0.0, "flip": false}, "and written over, not added twice")
	DirAccess.remove_absolute(path)
	var actor := Actor.new("p", null)
	var body: Vector2 = actor.sprite.body()
	var at := func(fx: String, opts: Dictionary) -> Vector2:      # from the bottom of the character's picture
		return Fx.new(actor, fx, opts, 1.0).position() - actor.last_feet - Vector2(0.0, body.y)
	expect(at.call("Gaia", {}) == Vector2(0, -191), "an effect's own placing is used")
	expect(at.call("Gaia", {"scale": 0.5}) == Vector2(0, -95.5), "its y shrinks with it")
	expect(is_equal_approx(at.call("Gaia", {"at": "top", "offset": [0, 5]}).y, body.x - body.y - 191 + 5), "a step can move it")
	expect(at.call("Slash1", {"at": "feet"}) == Vector2.ZERO, "the old names still work")
	# a frame with empty space around the art, placed by its middle: the effect goes by the art, not the frame
	var img := Image.create_empty(100, 100, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(40, 30, 20, 60), Color.WHITE)
	var sf := SpriteFrames.new()
	sf.add_animation("idle")
	sf.add_frame("idle", ImageTexture.create_from_image(img))
	actor.sprite.use_frames(sf, Vector2.ZERO, true, false, -1.0)
	var y := func(spot: String) -> float:
		return Fx.new(actor, "Slash1", {"at": spot}, 1.0).position().y - actor.last_feet.y
	expect(actor.sprite.body() == Vector2(-20, 40) and y.call("top") == -20.0 and y.call("center") == 10.0 and y.call("bottom") == 40.0,
			"top, center and bottom are those of the visible picture")
	var step: Array = Templates.steps_of({"template": "melee", "hit": "Slash1", "at": "bottom", "y": 12})[2]
	expect(step[2].at == "bottom" and step[2].offset == [0, 12], "a template has the position and y blanks")
	expect(not Templates.steps_of({"template": "melee", "hit": "Slash1"})[2][2].has("offset"), "and leaves them out when empty")


class Host:
	extends Node
	var time_scale := 1.0
	var log := []

	func char_center(who: String) -> Vector2:
		return Vector2(100.0, 100.0) if who == "p" else Vector2.ZERO

	func pause(_sec: float) -> void:
		pass

	func camera_to(who: String) -> void:
		log.append("to " + who)

	func camera_reset(_at_once: bool = false) -> void:
		log.append("back")


class Probe:
	var chor
	var seen := []

	func run_attack() -> void:
		seen.append(chor.board_alpha)

	func run_rest() -> void:
		pass


func test_stage() -> void:
	var host := Host.new()
	root.add_child(host)
	var chor := Choreographer.new()
	chor.host = host
	root.add_child(chor)
	chor.setup(null, null)
	var probe := Probe.new()
	probe.chor = chor
	await chor.perform("p", Templates.steps_of({"template": "mega_spell", "hit": "Slash1"}), probe)
	expect(probe.seen == [0.0], "a mega spell hits while the board is gone")
	expect(chor.board_alpha == 1.0 and host.log == ["to c", "back"], "then the board and the camera come back")
	host.log = []
	await chor.perform("p", ["hide_board", "camera_target"], probe)
	expect(chor.board_alpha == 1.0 and host.log == ["to c", "back"], "a sequence that forgets them gets them back at its end")
	expect(is_equal_approx(chor._wait_of("50%", 2.0, 1.0), 1.0) and chor._wait_of(true, 2.0, 1.0) == 2.0
			and is_equal_approx(chor._wait_of(30, 2.0, 1.0), 0.5), "a wait can be a part of the effect's length")
	chor.free()
	host.free()


func test_studio() -> void:
	var studio = load("res://scripts/anim_studio.gd").open_over(self)
	await process_frame
	expect(studio.tpl.get("template") == "melee" and not studio.step_box.visible and studio.hole_fields.has("hit"),
			"a templated domino shows its blanks, not the step editor")
	studio.use_template("melee_knockback")
	expect(studio.tpl.get("hit") == "Slash1" and studio.hole_fields.has("distance"), "another template keeps the blanks of the same name")
	studio.set_hole("distance", 40)
	expect(studio.tpl.distance == 40 and Actions.step_arg(studio.steps[_names(studio.steps).find("push")]) == 40, "a blank changes the steps")
	studio.use_effect("Hit1")
	expect(studio.tpl.hit == "Hit1", "an effect from the browser goes in the template's effect blank")
	studio.use_template("")
	expect(studio.tpl.is_empty() and studio.step_box.visible and _names(studio.steps).has("push"), "own steps: the template's steps, editable")
	var step := ["fx", "Slash1", {"wait": "40%"}]
	studio.steps = [step]
	studio._fill(0)
	studio._show_step(0)
	expect(studio.pct_c.button_pressed and studio._make_step(step) == step, "a part-of-the-effect wait reads back")
	studio.close()
