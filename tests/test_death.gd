extends SceneTree
## Tests for the enemy death animations: the death types and their shader files, which enemy dies how, the frame the shader
## plays on, and the hook the game calls when the enemy is defeated. The shaders themselves are only compiled when the game
## draws them, so watch each one once (set DeathFx.preview = "dust" and use the debug End battle button). Run:
##   godot --headless -s tests/test_death.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const DeathFx = preload("res://scripts/anim/death_fx.gd")

var fails := 0
var checks := 0


## A UI that records the death it was asked to play.
class DeathUI extends "res://scripts/null_ui.gd":
	var types: Array = []
	var plays := true

	func foe_died(type: String) -> bool:
		types.append(type)
		return plays


func expect(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", label)
	else:
		fails += 1
		print("FAIL  ", label)


func _initialize() -> void:
	test_types()
	test_foes()
	test_snapshot()
	await test_hook()
	print("CHECKS: ", checks, "  FAILURES: ", fails)
	quit(fails)


func test_types() -> void:
	expect(DeathFx.TYPES.size() == 8, "there are 8 death types")
	for type in DeathFx.TYPES:
		var sh := DeathFx.shader(type)
		expect(sh != null and sh.code.contains("shader_type canvas_item;") and sh.code.contains("uniform float progress"),
				"%s is a canvas shader with a progress uniform (%s)" % [type, DeathFx.path(type)])
		expect(DeathFx.seconds(type) > 0.0, "%s takes some time" % type)
	expect(DeathFx.pick("dust") == "dust" and DeathFx.pick("no_such_death") == "fade" and DeathFx.pick("") == "fade",
			"an unknown death type is a fade")
	DeathFx.preview = "burn"
	expect(DeathFx.pick("dust") == "burn", "the preview overrides every enemy")
	DeathFx.preview = "nonsense"
	expect(DeathFx.pick("dust") == "dust", "a preview that is not a type is ignored")
	DeathFx.preview = ""


func test_foes() -> void:
	var ok := true
	for title in Foe.DEATH:
		ok = ok and DeathFx.TYPES.has(Foe.DEATH[title])
	expect(ok, "every enemy dies with a type that exists")
	var distinct := {}
	for title in Foe.DEATH:
		distinct[Foe.DEATH[title]] = true
	expect(distinct.size() >= 4, "the enemies do not all die the same way")
	var named := Foe.new(2)
	expect(named.death_type() == Foe.DEATH[named.title], "an enemy dies the way foe.gd says")
	named.title = "Nobody"
	expect(named.death_type() == "fade", "an enemy that is not listed fades out")


func test_snapshot() -> void:
	var img := Image.create(4, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color.RED)
	var snap := DeathFx.snapshot(ImageTexture.create_from_image(img), Rect2(-2.0, -6.0, 4.0, 6.0))
	var pad_w := 4 + 2 * DeathFx.PAD_X
	var pad_h := 6 + DeathFx.PAD_TOP + DeathFx.PAD_BOTTOM
	expect(not snap.is_empty() and snap.size == Vector2(pad_w, pad_h) and snap.src == Vector2(4.0, 6.0),
			"the frame is copied with room around it")
	expect(is_equal_approx(snap.body.x, float(DeathFx.PAD_X) / pad_w) and is_equal_approx(snap.body.w, float(DeathFx.PAD_TOP + 6) / pad_h),
			"body says where the sprite is in it")
	var big: Image = snap.tex.get_image()
	expect(big.get_pixel(0, 0).a == 0.0 and big.get_pixel(DeathFx.PAD_X, DeathFx.PAD_TOP) == Color.RED,
			"the room is empty and the sprite is in the middle of it")
	var block := DeathFx.snapshot(null, Rect2(-12.0, -40.0, 24.0, 40.0))
	expect(not block.is_empty() and block.src == Vector2(24.0, 40.0), "an enemy without art dies as a white block")


func test_hook() -> void:
	var g := Game.new()
	var ui := DeathUI.new()
	g.ui = ui
	var expected: String = g.foe.death_type()
	g.foe.hp = 0
	await g.battle_won()
	expect(ui.types == [expected], "winning tells the UI how the enemy died, once")
	expect(g.death_pause == 0.4, "the victory screen waits less after a death that played")
	var h := Game.new()
	var quiet := DeathUI.new()
	quiet.plays = false
	h.ui = quiet
	h.foe.hp = 0
	await h.battle_won()
	expect(h.death_pause == 1.0, "and the usual second when nothing played")
