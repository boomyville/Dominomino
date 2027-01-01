extends Control
## Animation studio (dev tool). Title screen > Developer > Animation studio, or open scenes/anim_studio.tscn and press F6.
## Pick a domino, build its steps (see anim/actions.gd), Play, then Save: only the domino's "animation" line
## in dominoes.json is changed. "Browse" next to Effect shows every effect and who uses it (fx_gallery.gd).

const SfxLibrary = preload("res://scripts/sfx/sfx_library.gd")
const Actions = preload("res://scripts/anim/actions.gd")
const Choreographer = preload("res://scripts/anim/choreographer.gd")
const FxLibrary = preload("res://scripts/anim/fx_library.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const FxGallery = preload("res://scripts/fx_gallery.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const EffectFactory = preload("res://scripts/effects/effect_factory.gd")
const Settings = preload("res://scripts/settings.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")
const PipMetric = preload("res://scripts/pip_metric.gd")

const SPOTS_AT := ["(effect's own)", "top", "center", "bottom"]
const SCREEN_STEPS := ["shake", "shake_target", "flash_screen", "flash_target"]
const DIRS := ["(default)", "x", "y", "both", "angle"]
const Templates = preload("res://scripts/anim/templates.gd")

const OWN_STEPS := "(own steps)"
const POSES := ["slash", "stab", "cast", "lunge", "summon", "defend", "evade"]
const WHERE := ["user", "target"]
const STAGE_STEPS := ["hide_board", "show_board", "camera_target", "camera_reset", "wait_fx"]
const FADES := ["out", "in", "inout"]
const WHO := ["(default)", "user", "target"]
const HIT_POSES := ["slash", "stab", "cast", "lunge"]
## steps that take a number, with the one a new step starts with
const NUMBERED := {"move_to_enemy": 24, "advance": 24, "jump": 20, "push": 12, "lift": 20, "hold": 10}


## The two characters and their effects, drawn at 2x. Also the "host" the Choreographer asks for positions.
class Stage extends Node2D:
	## the same way round as the board (game.gd CH): enemy top left, player bottom right
	const SPOTS := {"c": Vector2(60, 140), "p": Vector2(188, 204)}
	var chor
	var time_scale := 1.0
	var hit_t := 0
	var hit_on := "c"

	var _camera: Tween = null
	var _home = null                 # where the stage was before the camera moved

	func char_center(who: String) -> Vector2:
		return SPOTS[who]

	## The camera of a mega spell: the stage slides so the character is in the middle of the picture.
	func camera_to(who: String) -> void:
		if _home == null:
			_home = position
		await _slide(_home + ((SPOTS.c + SPOTS.p) / 2.0 - SPOTS[who]) * scale)

	func camera_reset(at_once: bool = false) -> void:
		if _home == null:
			return
		if at_once:
			if _camera != null:
				_camera.kill()
			position = _home
			return
		await _slide(_home)

	func _slide(to: Vector2) -> void:
		if _camera != null:
			_camera.kill()
		_camera = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_camera.tween_property(self, "position", to, 0.25 * time_scale)
		await get_tree().create_timer(0.25 * time_scale).timeout

	func pause(sec: float) -> void:
		await get_tree().create_timer(sec * time_scale).timeout

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for who in ["c", "p"]:
			var at: Vector2 = SPOTS[who]
			draw_polyline(PackedVector2Array([at + Vector2(-32, 0), at + Vector2(0, -16), at + Vector2(32, 0),
					at + Vector2(0, 16), at + Vector2(-32, 0)]), Color(Color.GRAY, chor.board_alpha), 1.0)
			var other: Vector2 = SPOTS["c" if who == "p" else "p"]
			chor.actors[who].draw(self, at - Vector2(0, 4), (other - at).normalized(), 1.0)
		chor.draw_fx(self)
		if Time.get_ticks_msec() - hit_t < 400:
			draw_string(ThemeDB.fallback_font, chor.actors[hit_on].last_feet - Vector2(12, 70), "HIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.RED)


## Stands in for the effect runner: a damage step only shows the hit, no game is running.
class FakeCursor:
	var stage
	var hits := 1
	var target := "c"               # who is hit
	## like effect_multi_hit: one reaction per hit, and the choreographer repeats the strike between them
	func run_attack() -> void:
		for i in hits:
			stage.hit_t = Time.get_ticks_msec()
			stage.hit_on = target
			stage.chor.react(target, "damage")
			await stage.chor.hit_beat(i < hits - 1)
	func run_rest() -> void:
		pass


var path := DominoSchema.CATALOGUE_FILE
var steps: Array = []
var tpl := {}                  # {"template": id, ...holes} when the domino uses a template, else empty
var tpl_o := OptionButton.new()
var holes := VBoxContainer.new()
var hole_fields := {}          # param key -> its control
var _browse_key := ""          # the template hole the effect browser is filling
var pct_c := CheckBox.new()
var step_box: Control          # the step editor and its buttons, hidden while a template is used
static var saved := {}         # name -> steps saved since the game started (the preloaded catalogue is stale after a save)
var old_speed := ""
var playing := false
var stage := Stage.new()
var domino_o := OptionButton.new()
var list := ItemList.new()
var step_o := OptionButton.new()
var num := SpinBox.new()
var fx_o := OptionButton.new()
var sound_o := OptionButton.new()
var who_o := OptionButton.new()
var size_s := SpinBox.new()
var hits_s := SpinBox.new()
var wait_s := SpinBox.new()
var tint_e := LineEdit.new()
var then_e := LineEdit.new()
var loop_c := CheckBox.new()
var slow_c := CheckBox.new()
var at_o := OptionButton.new()
var off_x := SpinBox.new()
var off_y := SpinBox.new()
var flip_c := CheckBox.new()
var used_l := Label.new()
var each_c := CheckBox.new()
var sec_s := SpinBox.new()
var power_s := SpinBox.new()
var dir_o := OptionButton.new()
var angle_s := SpinBox.new()
var color_b := ColorPickerButton.new()
var fade_o := OptionButton.new()
var rows := {}                 # row name -> its control: only the rows the step uses are shown
var gallery: Control
var status := Label.new()


## Over the running game, on a layer of its own. Close (or Esc) removes it.
static func open_over(tree: SceneTree) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 121
	var studio: Control = load("res://scripts/anim_studio.gd").new()
	layer.add_child(studio)
	tree.root.add_child(layer)
	return studio


func close() -> void:
	if get_tree().current_scene == self:     # run on its own with F6
		get_tree().quit()
	else:
		get_parent().queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if gallery.visible:
			gallery.visible = false
		else:
			close()


func _exit_tree() -> void:
	Settings.anim_speed = old_speed


func _ready() -> void:
	theme = UiThemes.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	old_speed = Settings.anim_speed
	Settings.anim_speed = "medium"           # not saved: Instant would play nothing here
	var bg := ColorRect.new()
	bg.color = UiThemes.pal().clear
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	stage.scale = Vector2(2, 2)
	var chor = Choreographer.new()
	chor.host = stage
	stage.chor = chor
	stage.add_child(chor)
	chor.setup(load("res://images/battler_sprites/player_still.png"), load("res://images/battler_sprites/enemy_still.png"))
	add_child(stage)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	box.offset_left = -500
	box.offset_right = -10
	add_child(box)

	for r in Dominoes.CATALOGUE:
		domino_o.add_item(str(r.name))
	domino_o.item_selected.connect(func(_i): load_domino())
	_row(box, "Domino", domino_o)
	hits_s.min_value = 1
	hits_s.max_value = 9
	_row(box, "Preview hits", hits_s)
	tpl_o.add_item(OWN_STEPS)
	for id in Templates.all():
		tpl_o.add_item(str(Templates.all()[id].name))
		tpl_o.set_item_metadata(tpl_o.item_count - 1, id)
	tpl_o.tooltip_text = "A ready made sequence: only fill in its blanks. \"(own steps)\" turns it into steps you can edit"
	tpl_o.item_selected.connect(func(i): use_template("" if i == 0 else str(tpl_o.get_item_metadata(i))))
	_row(box, "Template", tpl_o)
	box.add_child(holes)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.item_selected.connect(_show_step)
	box.add_child(list)

	for s in ["move_to_enemy", "advance", "jump", "return_to_base", "slash", "stab", "lunge", "cast", "summon", "defend",
			"evade", "damage", "fall", "rise", "fx", "sound", "damage_enemy", "effects", "push", "lift", "target_to_base", "hold"] + SCREEN_STEPS + STAGE_STEPS:
		step_o.add_item(s)
	fx_o.add_item("(none, tint only)")
	for f in FxGallery.effects():
		fx_o.add_item(f)
	fx_o.item_selected.connect(func(_i): _show_usage())
	for n in SfxLibrary.EventSounds.EVENTS + SfxLibrary.names():
		sound_o.add_item(n)
	sound_o.item_selected.connect(func(i): SfxLibrary.play(self, sound_o.get_item_text(i)))
	for w in WHO:
		who_o.add_item(w)
	num.min_value = -300
	num.max_value = 300
	num.value = NUMBERED.move_to_enemy
	step_o.item_selected.connect(func(i):
		var sname: String = step_o.get_item_text(i)
		num.value = NUMBERED.get(sname, 0)
		if SCREEN_STEPS.has(sname):
			_screen_fields(sname, {})
		_default_each()
		_show_rows())
	size_s.min_value = 0.25
	size_s.max_value = 6
	size_s.step = 0.25
	size_s.value = 1
	wait_s.min_value = -1
	wait_s.max_value = 600
	wait_s.value = -1
	tint_e.placeholder_text = "#ff9090"
	var editor := VBoxContainer.new()
	step_box = editor
	box.add_child(editor)
	_row(editor, "Step", step_o)
	rows["num"] = _row(editor, "Pixels / frames", num)
	rows["sound"] = _row(editor, "Sound", sound_o)
	var pick := HBoxContainer.new()
	fx_o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fx_o.clip_text = true
	pick.add_child(fx_o)
	var browse := Button.new()
	browse.text = "Browse"
	browse.pressed.connect(browse_effects)
	pick.add_child(browse)
	rows["effect"] = _row(editor, "Effect", pick)
	used_l.clip_text = true
	used_l.mouse_filter = Control.MOUSE_FILTER_PASS
	editor.add_child(used_l)
	rows["on"] = _row(editor, "On", who_o)
	for a in SPOTS_AT:
		at_o.add_item(a)
	var spot := HBoxContainer.new()
	spot.add_child(at_o)
	for s in [off_x, off_y]:
		s.min_value = -200
		s.max_value = 200
		s.tooltip_text = "Offset from that spot in board pixels: x, then y (negative = up)"
		s.get_line_edit().add_theme_constant_override("minimum_character_width", 3)
		spot.add_child(s)
	flip_c.text = "Flip"
	spot.add_child(flip_c)
	rows["spot"] = _row(editor, "At, x, y", spot)
	for s in [sec_s, power_s]:
		s.step = 0.05 if s == sec_s else 1.0
		s.min_value = 0.05 if s == sec_s else 0.0
		s.max_value = 5 if s == sec_s else 100
	sec_s.value = 0.3
	power_s.value = 4
	for d in DIRS:
		dir_o.add_item(d)
	angle_s.min_value = -180
	angle_s.max_value = 180
	angle_s.tooltip_text = "Degrees, used with \"angle\": 0 = left-right, 90 = up-down"
	angle_s.editable = false
	dir_o.item_selected.connect(func(i): angle_s.editable = DIRS[i] == "angle")
	var dirs := HBoxContainer.new()
	dirs.add_child(dir_o)
	dirs.add_child(angle_s)
	color_b.edit_alpha = true
	color_b.color = Color.WHITE
	for f in FADES:
		fade_o.add_item(f)
	rows["sec"] = _row(editor, "Duration (seconds)", sec_s)
	rows["power"] = _row(editor, "Strength (pixels)", power_s)
	rows["dir"] = _row(editor, "Direction", dirs)
	rows["color"] = _row(editor, "Colour + alpha", color_b)
	rows["fade"] = _row(editor, "Fade", fade_o)
	rows["size"] = _row(editor, "Effect size", size_s)
	pct_c.text = "% of effect"
	var waits := HBoxContainer.new()
	wait_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	waits.add_child(wait_s)
	waits.add_child(pct_c)
	rows["wait"] = _row(editor, "Wait frames (-1 = all)", waits)
	each_c.button_pressed = true
	each_c.tooltip_text = "A multi-hit domino plays this step at every hit (it must come after the slash or cast)"
	rows["each"] = _row(editor, "Repeat each hit", each_c)
	who_o.item_selected.connect(func(_i): _default_each())
	rows["tint"] = _row(editor, "Tint", tint_e)
	then_e.placeholder_text = "damage step: slash, lunge"
	rows["then"] = _row(editor, "Next hit poses", then_e)
	_buttons(editor, {"Add": add_step, "Replace": replace_step, "Delete": delete_step,
			"Up": move_step.bind(-1), "Down": move_step.bind(1)})
	_buttons(box, {"Play": play.bind("p"), "Enemy plays": play.bind("c"), "Save": save, "Use default": use_default, "Close": close})
	loop_c.text = "Loop"
	slow_c.text = "Half speed"
	slow_c.toggled.connect(func(on): stage.time_scale = 2.0 if on else 1.0)
	var toggles := HBoxContainer.new()
	toggles.add_child(loop_c)
	toggles.add_child(slow_c)
	box.add_child(toggles)
	gallery = FxGallery.new()
	add_child(gallery)
	gallery.chosen.connect(use_effect)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status)
	load_domino()
	_show_rows()


func _row(box: Control, text: String, c: Control) -> Control:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 170
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(c)
	box.add_child(h)
	return h


## Only the rows the chosen step uses.
func _show_rows() -> void:
	var sname := step_o.get_item_text(step_o.selected)
	var fx := sname == "fx"
	var shaking := sname.begins_with("shake")
	var flashing := sname.begins_with("flash")
	var shown := {"sound": sname == "sound", "num": NUMBERED.has(sname), "effect": fx, "spot": fx, "size": fx, "tint": fx,
			"on": not (["shake", "flash_screen", "effects", "damage_enemy", "hold", "sound"] + STAGE_STEPS).has(sname) or sname == "camera_target",
			"wait": fx or shaking or flashing, "each": fx or shaking or flashing or sname == "sound", "then": sname == "damage_enemy",
			"sec": shaking or flashing, "power": shaking, "dir": shaking, "color": flashing, "fade": sname == "flash_screen"}
	for key in shown:
		rows[key].visible = shown[key]
	used_l.visible = fx


## "Repeat each hit" as it is for a step that does not say.
func _default_each() -> void:
	each_c.button_pressed = Actions.repeats_by_default(step_o.get_item_text(step_o.selected),
			WHO[who_o.selected] if who_o.selected > 0 else "")


## The shake and flash fields from a step's options (its defaults where it says nothing).
func _screen_fields(sname: String, o: Dictionary) -> void:
	sec_s.value = float(o.get("sec", Actions.SCREEN_SEC[sname]))
	power_s.value = float(o.get("power", 4.0))
	var d = o.get("dir", null)
	_select(dir_o, "(default)" if d == null else "angle" if d is float or d is int else str(d))
	angle_s.value = float(d) if d is float or d is int else 0.0
	angle_s.editable = d is float or d is int
	color_b.color = FxLibrary.color_of(o.get("color", Actions.SCREEN_COLOR.get(sname, "#ffffff")))
	_select(fade_o, str(o.get("fade", "out")))


func _buttons(box: Control, actions: Dictionary) -> HBoxContainer:
	var h := HBoxContainer.new()
	for text in actions:
		var b := Button.new()
		b.text = text
		b.pressed.connect(actions[text])
		h.add_child(b)
	box.add_child(h)
	return h


## Which dominoes play which effect: the file, plus what was saved since the game started.
func usage() -> Dictionary:
	var rows := DominoSchema.load_rows(path)
	for row in rows:
		if saved.has(str(row.name)):
			row["animation"] = saved[str(row.name)]
	return FxGallery.usage_of(rows)


func _picked_effect() -> String:
	return "" if fx_o.selected <= 0 else fx_o.get_item_text(fx_o.selected)


func _show_usage() -> void:
	var fx := _picked_effect()
	used_l.text = "" if fx == "" else FxGallery.used_text(usage().get(fx, []))
	used_l.tooltip_text = used_l.text


func browse_effects() -> void:
	_browse_key = ""
	gallery.open(usage(), _picked_effect())


## Browse for a template's effect hole.
func browse_hole(key: String) -> void:
	_browse_key = key
	gallery.open(usage(), str(Templates.values(tpl).get(key, "")))


## Use a template (its id), or with "" turn it into steps of the domino's own.
func use_template(id: String) -> void:
	if id == "":
		tpl = {}
	else:
		var next := {"template": id}
		var params: Array = Templates.all()[id].params
		for p in params:                      # holes of the same name keep what they had
			if tpl.has(p.key):
				next[p.key] = tpl[p.key]
		tpl = next
		steps = Templates.steps_of(tpl)
	_show_template()
	_fill(-1)
	status.text = "Own steps: edit them below. Save to keep it." if id == "" else "Template. Fill in its blanks, then Save."


## The template's name and one field per blank; the step editor only for own steps.
func _show_template() -> void:
	var id := str(tpl.get("template", ""))
	tpl_o.select(0)
	for i in range(1, tpl_o.item_count):
		if str(tpl_o.get_item_metadata(i)) == id:
			tpl_o.select(i)
	step_box.visible = id == ""
	for c in holes.get_children():
		holes.remove_child(c)
		c.queue_free()
	hole_fields = {}
	if id == "":
		return
	var v := Templates.values(tpl)
	for p in Templates.all()[id].params:
		var key: String = p.key
		var field: Control
		match str(p.type):
			"number":
				var n := SpinBox.new()
				n.step = 0.25 if key == "scale" else 1.0
				n.min_value = -300 if key == "y" else 0
				n.max_value = 300
				n.value = float(v[key])
				n.value_changed.connect(func(x): set_hole(key, x if key == "scale" else int(x)))
				field = n
			"color":
				var e := LineEdit.new()
				e.placeholder_text = "none, e.g. #ff0000"
				e.text = str(v[key])
				e.text_changed.connect(func(t): set_hole(key, t.strip_edges()))
				field = e
			_:
				var o := OptionButton.new()
				var choices: Array = POSES if p.type == "pose" else WHERE if p.type == "who" else SPOTS_AT if p.type == "at" \
						else ["(none)"] + Array(FxGallery.effects())
				for c in choices:
					o.add_item(c)
				_select(o, SPOTS_AT[0] if p.type == "at" and str(v[key]) == "" else str(v[key]))
				o.clip_text = true
				o.item_selected.connect(func(i): set_hole(key, "" if o.get_item_text(i) in ["(none)", SPOTS_AT[0]] else o.get_item_text(i)))
				field = o
		hole_fields[key] = field
		if p.type == "fx":
			var h := HBoxContainer.new()
			field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(field)
			var b := Button.new()
			b.text = "Browse"
			b.pressed.connect(browse_hole.bind(key))
			h.add_child(b)
			_row(holes, p.label, h)
		else:
			_row(holes, p.label, field)


## Fill one blank of the template. The default is not written down.
func set_hole(key: String, value) -> void:
	for p in Templates.all()[tpl.template].params:
		if p.key == key:
			if str(value) == str(p.default) or value == p.default:
				tpl.erase(key)
			else:
				tpl[key] = value
	steps = Templates.steps_of(tpl)
	_fill(-1)


## An effect picked in the browser: it replaces the selected fx step, else becomes a new one (after the selected step, or with
## none selected, before the damage), and plays.
func use_effect(fx: String) -> void:
	if not tpl.is_empty():
		var key := _browse_key
		if key == "":                       # the template's first effect hole
			for p in Templates.all()[tpl.template].params:
				if p.type == "fx":
					key = p.key
					break
		set_hole(key, fx)
		_show_template()
		status.text = "Added %s. Save to keep it." % fx
		play()
		return
	var i := _picked()
	var is_fx: bool = i >= 0 and Actions.step_name(steps[i]) == "fx"
	if is_fx:
		_show_step(i)                 # its own settings stay
	_select(step_o, "fx")
	_select(fx_o, fx)
	if not is_fx:
		_default_each()
	_show_rows()
	if is_fx:
		replace_step()
	else:
		var at: int = i + 1
		if i < 0:
			at = steps.size()
			for n in steps.size():
				if Actions.step_name(steps[n]) in ["damage_enemy", "effects", "hit"]:
					at = n
					break
		steps.insert(at, _make_step())
		_fill(at)
	_show_usage()
	status.text = "Added %s. Save to keep it." % fx
	play()


func domino_name() -> String:
	return domino_o.get_item_text(domino_o.selected)


func _default_steps(row: Dictionary) -> Array:
	var summons := false
	for fx in DominoSchema.to_row(row).get("fx", []):
		if EffectFactory.make(fx).is_attack():
			return Actions.ATTACK
		summons = summons or Actions.SUMMONERS.has(str(fx.get("k", "")))
	return Actions.SUMMON if summons else Actions.SKILL


## How many times this domino hits (level 1). Only for the preview: the battle counts its own hits.
func _hits_of(row: Dictionary) -> int:
	var base: Dictionary = DominoSchema.expand(row)
	for fx in DominoSchema.to_row(base).get("fx", []):
		var e = EffectFactory.make(fx)
		if not e.is_attack():
			continue
		var src = e.get("hits_src")
		var pips: Array = base.get("pips", [])
		if src != null and src != "" and pips.size() == 2:
			return maxi(1, PipMetric.of(src, int(pips[0]), int(pips[1])))
		return maxi(1, int(e.hits))
	return 1


func load_domino() -> void:
	var row: Dictionary = Dominoes.CATALOGUE[domino_o.selected]
	hits_s.value = _hits_of(row)
	var own = saved.get(domino_name(), row.get("animation", []))
	tpl = own.duplicate(true) if Templates.is_ref(own) else {}
	if not tpl.is_empty():
		steps = Templates.steps_of(tpl)
		status.text = "Uses a template."
	else:
		steps = (own if not own.is_empty() else _default_steps(row)).duplicate(true)
		status.text = "Its own animation." if not own.is_empty() else "Default animation (nothing saved for it)."
	_show_template()
	_fill(-1)


func _fill(select: int) -> void:
	list.clear()
	_show_usage()
	for s in steps:
		list.add_item(DominoSchema.literal(s))
	if select >= 0 and select < steps.size():
		list.select(select)


func _show_step(i: int) -> void:
	var s = steps[i]
	var o := Actions.step_opts(s)
	var sname := Actions.step_name(s)
	_select(step_o, sname)
	var arg = Actions.step_arg(s)
	num.value = float(arg) if NUMBERED.has(sname) and arg != null else float(NUMBERED.get(sname, 0))
	_select(fx_o, str(arg) if sname == "fx" else "")
	_select(sound_o, str(arg) if sname == "sound" else "")
	_select(who_o, str(o.get("on", "")))
	var at := str(o.get("at", SPOTS_AT[0]))
	_select(at_o, str(FxLibrary.OLD_NAMES.get(at, at)))
	var offset := FxLibrary.vector_of(o.get("offset", null))
	off_x.value = offset.x
	off_y.value = offset.y
	flip_c.button_pressed = bool(o.get("flip", false))
	if SCREEN_STEPS.has(sname):
		_screen_fields(sname, o)
	each_c.button_pressed = Choreographer.repeats(s)
	_show_rows()
	_show_usage.call_deferred()
	size_s.value = float(o.get("scale", 1.0))
	var w = o.get("wait", true)
	pct_c.button_pressed = w is String and w.ends_with("%")
	wait_s.value = -1.0 if w is bool else str(w).to_float()
	tint_e.text = str(o.get("tint", ""))
	then_e.text = ", ".join(PackedStringArray(o.get("then", [])))


func _select(o: OptionButton, text: String) -> void:
	o.select(0)
	for i in o.item_count:
		if o.get_item_text(i) == text:
			o.select(i)


## The step the fields describe. Options the fields do not cover (offset, speed ...) are kept from `old`.
func _make_step(old = null):
	var sname := step_o.get_item_text(step_o.selected)
	var o: Dictionary = {}
	if old != null and Actions.step_name(old) == sname:
		o = Actions.step_opts(old).duplicate(true)
	if who_o.selected > 0:
		o["on"] = WHO[who_o.selected]
	else:
		o.erase("on")
	if sname == "fx":
		if size_s.value != 1.0:
			o["scale"] = size_s.value
		else:
			o.erase("scale")
		if wait_s.value >= 0:
			o["wait"] = _wait_value()
		elif not o.get("wait", true) is bool:
			o.erase("wait")
		if tint_e.text.strip_edges() != "":
			o["tint"] = tint_e.text.strip_edges()
		else:
			o.erase("tint")
		if at_o.selected > 0:
			o["at"] = SPOTS_AT[at_o.selected]
		else:
			o.erase("at")
		if off_x.value != 0.0 or off_y.value != 0.0:
			o["offset"] = [int(off_x.value), int(off_y.value)]
		else:
			o.erase("offset")
		if flip_c.button_pressed:
			o["flip"] = true
		else:
			o.erase("flip")
	if SCREEN_STEPS.has(sname):
		o["sec"] = snappedf(sec_s.value, 0.01)
		if sname.begins_with("shake"):
			o["power"] = int(power_s.value)
			var d: String = DIRS[dir_o.selected]
			if d == "(default)":
				o.erase("dir")
			else:
				o["dir"] = int(angle_s.value) if d == "angle" else d
		else:
			o["color"] = "#" + color_b.color.to_html(color_b.color.a < 1.0)
		if sname == "flash_screen":
			o["fade"] = FADES[fade_o.selected]
		if ["shake", "flash_screen"].has(sname):
			o.erase("on")
		if wait_s.value >= 0:
			o["wait"] = _wait_value()
		elif not o.get("wait", true) is bool:
			o.erase("wait")
	if sname == "damage_enemy":
		var then := []
		for word in then_e.text.to_lower().split(",", false):
			if HIT_POSES.has(word.strip_edges()):
				then.append(word.strip_edges())
			else:
				status.text = "Not a hit pose: %s (use %s)" % [word.strip_edges(), ", ".join(PackedStringArray(HIT_POSES))]
		if then.is_empty():
			o.erase("then")
		else:
			o["then"] = then
	if sname == "fx" or sname == "sound" or SCREEN_STEPS.has(sname):
		if each_c.button_pressed == Actions.repeats_by_default(sname, str(o.get("on", ""))):
			o.erase("each_hit")
		else:
			o["each_hit"] = each_c.button_pressed
	var step: Array = [sname]
	if sname == "fx":
		step.append("" if fx_o.selected == 0 else fx_o.get_item_text(fx_o.selected))
	elif sname == "sound":
		step.append(sound_o.get_item_text(sound_o.selected) if sound_o.selected >= 0 else "")
	elif NUMBERED.has(sname):
		step.append(int(num.value))
	if not o.is_empty():
		step.append(o)
	return step[0] if step.size() == 1 else step


## The "wait" the wait fields say: frames, or a part of the effect's length.
func _wait_value():
	return "%d%%" % int(wait_s.value) if pct_c.button_pressed else int(wait_s.value)


func _picked() -> int:
	var s := list.get_selected_items()
	return -1 if s.is_empty() else s[0]


func add_step() -> void:
	var i := _picked()
	var at := steps.size() if i < 0 else i + 1
	steps.insert(at, _make_step())
	_fill(at)


func replace_step() -> void:
	var i := _picked()
	if i >= 0:
		steps[i] = _make_step(steps[i])
		_fill(i)


func delete_step() -> void:
	var i := _picked()
	if i >= 0:
		steps.remove_at(i)
		_fill(mini(i, steps.size() - 1))


func move_step(by: int) -> void:
	var i := _picked()
	if i >= 0 and i + by >= 0 and i + by < steps.size():
		var s = steps[i]
		steps[i] = steps[i + by]
		steps[i + by] = s
		_fill(i + by)


## who: "p" the player performs the steps (as in battle), "c" the enemy does, at the player.
func play(who: String = "p") -> void:
	if playing:
		return
	playing = true
	while true:
		stage.chor.reset()
		var cursor := FakeCursor.new()
		cursor.stage = stage
		cursor.target = "c" if who == "p" else "p"
		cursor.hits = int(hits_s.value)
		await stage.chor.perform(who, steps.duplicate(true), cursor)
		await stage.pause(0.6)
		if not loop_c.button_pressed:
			break
	playing = false


func save() -> void:
	if steps.is_empty():
		status.text = "No steps. Use default removes the animation."
		return
	_write(tpl.duplicate(true) if not tpl.is_empty() else steps.duplicate(true))


func use_default() -> void:
	if _write([]):
		load_domino()


## Put (or with no steps, take out) the "animation" of this domino's entry: a list of steps or a template.
func _write(new_steps) -> bool:
	if not OS.has_feature("editor"):
		status.text = "Saving only works when run from the Godot editor."
		return false
	var rows := DominoSchema.load_rows(path)
	var at := DominoSchema.find_row(rows, domino_name())
	if at < 0:
		status.text = "Could not find this domino's entry, nothing written."
		return false
	if new_steps.is_empty():
		rows[at].erase("animation")
	else:
		rows[at]["animation"] = new_steps
		if new_steps is Dictionary:
			rows[at].erase("animation_fast")       # a template brings its own fast sequence
	var problem := DominoSchema.write_rows(rows, path)
	if problem != "":
		status.text = problem
		return false
	saved[domino_name()] = new_steps
	status.text = "Saved. Check git diff."
	return true
