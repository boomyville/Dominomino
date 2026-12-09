extends CanvasLayer
## "Create a domino" / "Edit a domino": a window for making or changing a domino without writing the table by hand. Drop-downs and fields on the left, the
## card as it will look on the right (with anything wrong in red). Save writes the entry into dominoes.gd, above the marker line
## after Garbage; that only works when the game runs from the Godot editor (a running game cannot write into res://).
## Copy puts the same text on the clipboard. A new domino is in the game the next time it starts.
## Edit mode (open(game, "Slash"), or the Edit button in the library): the form starts as that domino, the name is locked and Save
## replaces its entry in dominoes.gd. What the form has no field for ("levels", a hand-written animation) is kept as it was.
## The Help button opens a long text on how to make a domino with several effects (domino_help.gd).
##
## It is a CanvasLayer in the root of the scene tree, like the domino modal (DominoCreator.of(tree)). The form reads and writes
## the readable row format of dominoes.gd, see domino_schema.gd.

const DominoSchema = preload("res://scripts/domino_schema.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Actions = preload("res://scripts/anim/actions.gd")
const DominoHelp = preload("res://scripts/domino_help.gd")
const MAIN_THEME: Theme = preload("res://themes/main_theme.tres")

const NO_NUMBER := "(no number)"
const DEFAULT_PIPS := "(both pips added)"
const AUTOMATIC := "Automatic (from the effects)"
const KEEP := "Keep what dominoes.gd has"
const ANIMATIONS := {
	AUTOMATIC: null,
	"Melee attack": "melee",
	"Melee attack with a sprite effect": "melee_fx",
	"Cast (skill)": "cast",
	"Summon": "summon",
	KEEP: "keep",
}
## What the "Add effect" button adds.
const NEW_EFFECT := {"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0}
## The keys of an effect the form has a field for. Any other key goes into that effect's extras box.
const EFFECT_FIELDS := ["type", "scaling", "per_pip", "pips_per_point", "plus", "amount", "hits", "pips_used"]
const PIP_MODES := ["Fixed", "Unstable (rolled each battle)", "Volatile (rolled each turn)"]

var holder: Control
var shade: ColorRect
var form: VBoxContainer
var preview_box: VBoxContainer
var card_holder: Control
var problems_l: RichTextLabel
var result_l: Label
var save_b: Button
var copy_b: Button
var title_l: Label
var load_o: OptionButton        # "(new domino)" and every domino, to switch what is being edited
var help_holder: Control
var help_text: RichTextLabel
var _editing := ""              # the name of the domino being edited, "" when making a new one
var _orig := {}                 # its readable row as dominoes.gd has it (for what the form cannot show)

var name_e: LineEdit
var rarity_o: OptionButton
var tier_row: HBoxContainer
var tier_o: OptionButton
var pip_mode := []              # OptionButton for each pip
var pip_lo := []                # SpinBox
var pip_hi := []                # SpinBox (only for a range)
var pip_to := []                # the "to" label between them
var condition_o: OptionButton
var ephemeral_c: CheckBox
var top_c: CheckBox
var short_e: LineEdit
var long_e: LineEdit
var effects_box: VBoxContainer
var anim_o: OptionButton
var fx_e: LineEdit
var _game = null
var _effect_rows := []          # {"box": Control, "type", "scaling", "a", "b", "hits", "used", "extra", "a_l", "b_l"}


func _init() -> void:
	name = "DominoCreator"
	layer = 121
	holder = Control.new()
	holder.theme = MAIN_THEME
	holder.visible = false
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	shade = ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.7)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(shade)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	margin.add_child(outer)
	title_l = Label.new()
	title_l.text = "Create a domino"
	title_l.theme_type_variation = &"HeadingText"
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(title_l)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	outer.add_child(cols)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(600, 520)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	form = VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 6)
	scroll.add_child(form)
	preview_box = VBoxContainer.new()
	preview_box.custom_minimum_size = Vector2(300, 0)
	preview_box.add_theme_constant_override("separation", 8)
	cols.add_child(preview_box)
	_build_form()
	_build_preview()
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 10)
	outer.add_child(bar)
	save_b = _button("Save into dominoes.gd", _on_save)
	bar.add_child(save_b)
	copy_b = _button("Copy entry", _on_copy)
	bar.add_child(copy_b)
	bar.add_child(_button("Help", _open_help))
	bar.add_child(_button("Close", close))
	result_l = Label.new()
	result_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_l.custom_minimum_size = Vector2(900, 0)
	result_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(result_l)
	_build_help()


## The shared window (made on first use).
static func of(tree: SceneTree):
	var w = tree.root.get_node_or_null("DominoCreator")
	if w == null:
		w = load("res://scripts/domino_creator.gd").new()
		tree.root.add_child(w)
	return w


## game: for the preview card (the card reads the game for its numbers). null makes a throwaway one.
## edit_name: the name of a domino to change ("" makes a new one).
func open(game = null, edit_name: String = "") -> void:
	_game = game if game != null else load("res://scripts/game.gd").new()
	help_holder.visible = false
	_fill_load_list()
	holder.visible = true
	start(edit_name)
	name_e.grab_focus()


## Start a new domino ("") or the editing of one (its name).
func start(edit_name: String = "") -> void:
	result_l.text = ""
	save_b.tooltip_text = "" if OS.has_feature("editor") else "Only works when the game runs from the Godot editor"
	var row := catalogue_row(edit_name) if edit_name != "" else {}
	if edit_name != "" and row.is_empty():
		result_l.text = "There is no domino called \"%s\"." % edit_name
		edit_name = ""
	_editing = edit_name
	_orig = row
	title_l.text = "Edit a domino: " + edit_name if edit_name != "" else "Create a domino"
	var at := 0
	for i in load_o.item_count:
		if edit_name != "" and load_o.get_item_text(i) == edit_name:
			at = i
	load_o.select(at)
	_reset_form()
	if edit_name != "":
		_load_row(row)
	name_e.editable = edit_name == ""
	_refresh()


## The readable row of a domino in dominoes.gd (a copy), {} if there is none of that name.
func catalogue_row(name_: String) -> Dictionary:
	for r in Dominoes.CATALOGUE:
		if r.get("name", "") == name_:
			return r.duplicate(true)
	return {}


func _fill_load_list() -> void:
	load_o.clear()
	load_o.add_item("(new domino)")
	for r in Dominoes.CATALOGUE:
		load_o.add_item(str(r.get("name", "?")))


func is_open() -> bool:
	return holder.visible


func close() -> void:
	holder.visible = false


func _input(event: InputEvent) -> void:
	if holder.visible and event.is_action_pressed("ui_cancel"):
		if help_holder.visible:
			help_holder.visible = false
		else:
			close()
		get_viewport().set_input_as_handled()


# ---------- the form ----------

func _build_form() -> void:
	load_o = OptionButton.new()
	load_o.item_selected.connect(func(i: int): start("" if i == 0 else load_o.get_item_text(i)))
	form.add_child(_labelled("Edit existing", load_o))
	name_e = LineEdit.new()
	name_e.placeholder_text = "Name, e.g. Flame Jab"
	name_e.text_changed.connect(_on_any)
	form.add_child(_labelled("Name", name_e))

	rarity_o = _option(DominoSchema.RARITY.keys(), "common")
	tier_o = _option(["common", "uncommon", "rare"], "common")
	var rr := HBoxContainer.new()
	rr.add_theme_constant_override("separation", 8)
	rr.add_child(rarity_o)
	tier_row = HBoxContainer.new()
	var tl := Label.new()
	tl.text = "weapon strength"
	tier_row.add_child(tl)
	tier_row.add_child(tier_o)
	rr.add_child(tier_row)
	form.add_child(_labelled("Rarity", rr))

	for i in 2:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var mode := _option(PIP_MODES, PIP_MODES[0])
		var lo := _spin(0, 6, 1, 2 if i == 0 else 1)
		var hi := _spin(0, 6, 1, 4)
		hi.visible = false
		var to := Label.new()
		to.text = "to"
		to.visible = false
		mode.item_selected.connect(func(_idx: int):
			_pip_vis(i)
			_on_any())
		row.add_child(mode)
		row.add_child(lo)
		row.add_child(to)
		row.add_child(hi)
		pip_mode.append(mode)
		pip_lo.append(lo)
		pip_hi.append(hi)
		pip_to.append(to)
		form.add_child(_labelled("Left pip" if i == 0 else "Right pip", row))

	condition_o = _option(DominoSchema.CONDITION.keys(), "always")
	form.add_child(_labelled("Can be played", condition_o))
	var flags := HBoxContainer.new()
	ephemeral_c = _check("Ephemeral (discarded at the end of the turn)")
	top_c = _check("Starts on top of the stack")
	flags.add_child(ephemeral_c)
	flags.add_child(top_c)
	form.add_child(_labelled("Options", flags))
	short_e = LineEdit.new()
	short_e.placeholder_text = "optional, e.g. {0}{damage}"
	short_e.text_changed.connect(_on_any)
	form.add_child(_labelled("Short text", short_e))
	long_e = LineEdit.new()
	long_e.placeholder_text = "optional, e.g. Deal {0} damage."
	long_e.text_changed.connect(_on_any)
	form.add_child(_labelled("Long text", long_e))

	var eh := HBoxContainer.new()
	var el := Label.new()
	el.text = "Effects"
	el.theme_type_variation = &"HeadingText"
	el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eh.add_child(el)
	eh.add_child(_button("Add effect", func():
		_add_effect()
		_on_any()))
	form.add_child(eh)
	effects_box = VBoxContainer.new()
	effects_box.add_theme_constant_override("separation", 6)
	form.add_child(effects_box)
	_add_effect()

	anim_o = _option(ANIMATIONS.keys(), AUTOMATIC)
	anim_o.item_selected.connect(func(_i):
		fx_e.visible = _anim_key() == "melee_fx"
		_on_any())
	fx_e = LineEdit.new()
	fx_e.placeholder_text = "sprite effect name, e.g. strike (scenes/fx)"
	fx_e.visible = false
	fx_e.text_changed.connect(_on_any)
	var ar := VBoxContainer.new()
	ar.add_child(anim_o)
	ar.add_child(fx_e)
	form.add_child(_labelled("Animation", ar))


## One effect: type, scaling and its numbers. preset fills it in (a readable effect row).
func _add_effect(preset = null) -> void:
	if preset == null:
		preset = NEW_EFFECT
	var panel := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 6)
	var type_o := _option(DominoSchema.EFFECT.keys(), str(preset.get("type", "damage")))
	var scaling_o := _option([NO_NUMBER] + DominoSchema.SCALING.keys(), str(preset.get("scaling", NO_NUMBER)))
	r1.add_child(type_o)
	r1.add_child(scaling_o)
	var rm := _button("Remove", Callable())
	r1.add_child(rm)
	v.add_child(r1)
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 6)
	var a_l := Label.new()
	var a_s := _spin(0, 20, 0.01, float(preset.get("per_pip", preset.get("pips_per_point", 1))))
	var b_l := Label.new()
	var b_s := _spin(-20, 50, 1, float(preset.get("plus", preset.get("amount", 0))))
	var hits_l := Label.new()
	hits_l.text = "hits"
	var hits_s := _spin(0, 12, 1, float(preset.get("hits", 0)))
	for c in [a_l, a_s, b_l, b_s, hits_l, hits_s]:
		r2.add_child(c)
	v.add_child(r2)
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 6)
	var ul := Label.new()
	ul.text = "number comes from"
	var used_o := _option([DEFAULT_PIPS] + DominoSchema.PIPS_USED.keys(), str(preset.get("pips_used", DEFAULT_PIPS)))
	var extra := LineEdit.new()
	extra.placeholder_text = "extras: key=value, key=value (domino=Phantom Shiv, where=board...)"
	var rest := []
	for k in preset:
		if not EFFECT_FIELDS.has(k):
			rest.append("%s=%s" % [k, str(preset[k])])
	extra.text = ", ".join(PackedStringArray(rest))
	extra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extra.text_changed.connect(_on_any)
	r3.add_child(ul)
	r3.add_child(used_o)
	v.add_child(r3)
	v.add_child(extra)
	var row := {"box": panel, "type": type_o, "scaling": scaling_o, "a": a_s, "b": b_s, "hits": hits_s,
			"used": used_o, "extra": extra, "a_l": a_l, "b_l": b_l}
	_effect_rows.append(row)
	effects_box.add_child(panel)
	var labels := func(_i = null):
		_effect_labels(row)
		_on_any()
	scaling_o.item_selected.connect(labels)
	type_o.item_selected.connect(_on_any)
	used_o.item_selected.connect(_on_any)
	rm.pressed.connect(func():
		_effect_rows.erase(row)
		panel.queue_free()
		_on_any())
	_effect_labels(row)


## The two number fields mean different things for each scaling.
func _effect_labels(row: Dictionary) -> void:
	var sc: String = row.scaling.get_item_text(row.scaling.selected)
	var a_used := sc != "fixed" and sc != NO_NUMBER
	var b_used := sc != NO_NUMBER
	row.a_l.text = "pips per point" if sc == "divided_up" or sc == "divided_down" else "per pip"
	row.b_l.text = "amount" if sc == "fixed" else "plus"
	for c in [row.a_l, row.a]:
		c.visible = a_used
	for c in [row.b_l, row.b]:
		c.visible = b_used


func _pip_vis(i: int) -> void:
	var range_: bool = pip_mode[i].selected > 0
	pip_hi[i].visible = range_
	pip_to[i].visible = range_


## The form as it is for a brand new domino.
func _reset_form() -> void:
	name_e.text = ""
	_select(rarity_o, "common")
	_select(tier_o, "common")
	for i in 2:
		pip_mode[i].select(0)
		pip_lo[i].set_value_no_signal(2 if i == 0 else 1)
		pip_hi[i].set_value_no_signal(4)
		_pip_vis(i)
	_select(condition_o, "always")
	ephemeral_c.set_pressed_no_signal(false)
	top_c.set_pressed_no_signal(false)
	short_e.text = ""
	long_e.text = ""
	for row in _effect_rows:
		effects_box.remove_child(row.box)
		row.box.queue_free()
	_effect_rows.clear()
	_add_effect()
	_select(anim_o, AUTOMATIC)
	anim_o.set_item_disabled(anim_o.item_count - 1, true)       # "keep" only makes sense for a domino that has an animation
	fx_e.text = ""
	fx_e.visible = false


## Fill the form from a readable row (a domino of dominoes.gd).
func _load_row(r: Dictionary) -> void:
	name_e.text = str(r.get("name", ""))
	_select(rarity_o, str(r.get("rarity", "common")))
	_select(tier_o, str(r.get("weapon_tier", "common")))
	var pips: Array = r.get("pips", [0, 0])
	for i in 2:
		var x = pips[i]
		if x is Dictionary:
			var key := "unstable" if x.has("unstable") else "volatile"
			pip_mode[i].select(1 if key == "unstable" else 2)
			pip_lo[i].set_value_no_signal(x[key][0])
			pip_hi[i].set_value_no_signal(x[key][1])
		else:
			pip_mode[i].select(0)
			pip_lo[i].set_value_no_signal(x)
		_pip_vis(i)
	_select(condition_o, str(r.get("condition", "always")))
	ephemeral_c.set_pressed_no_signal(r.get("ephemeral", false))
	top_c.set_pressed_no_signal(r.get("starts_on_top", false))
	short_e.text = str(r.get("short_text", ""))
	long_e.text = str(r.get("long_text", ""))
	for row in _effect_rows:
		effects_box.remove_child(row.box)
		row.box.queue_free()
	_effect_rows.clear()
	for e in r.get("effects", []):
		_add_effect(e)
	if r.has("animation"):
		_select(anim_o, KEEP)
		anim_o.set_item_disabled(anim_o.item_count - 1, false)


func _select(o: OptionButton, text: String) -> void:
	for i in o.item_count:
		if o.get_item_text(i) == text:
			o.select(i)
			return


# ---------- the help window ----------

func _build_help() -> void:
	help_holder = Control.new()
	help_holder.visible = false
	help_holder.mouse_filter = Control.MOUSE_FILTER_STOP
	help_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(help_holder)
	var shade2 := ColorRect.new()
	shade2.color = Color(0.0, 0.0, 0.0, 0.6)
	shade2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade2.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			help_holder.visible = false)
	help_holder.add_child(shade2)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	help_holder.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	help_text = RichTextLabel.new()
	help_text.bbcode_enabled = true
	help_text.fit_content = false
	help_text.scroll_active = true
	help_text.custom_minimum_size = Vector2(760, 420)
	help_text.text = DominoHelp.TEXT
	box.add_child(help_text)
	var close_h := _button("Close help", func(): help_holder.visible = false)
	close_h.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(close_h)


func _open_help() -> void:
	help_holder.visible = true
	help_text.scroll_to_line(0)


# ---------- reading the form ----------

## The readable row the form describes.
func read_row() -> Dictionary:
	var r := {"name": name_e.text.strip_edges()}
	var rarity := rarity_o.get_item_text(rarity_o.selected)
	r["rarity"] = rarity
	tier_row.visible = rarity == "weapon"
	if rarity == "weapon":
		r["weapon_tier"] = tier_o.get_item_text(tier_o.selected)
	var pips := []
	for i in 2:
		var lo := int(pip_lo[i].value)
		var hi := int(pip_hi[i].value)
		match pip_mode[i].selected:
			1: pips.append({"unstable": [lo, hi]})
			2: pips.append({"volatile": [lo, hi]})
			_: pips.append(lo)
	r["pips"] = pips
	r["condition"] = condition_o.get_item_text(condition_o.selected)
	if short_e.text != "":
		r["short_text"] = short_e.text
	if long_e.text != "":
		r["long_text"] = long_e.text
	if ephemeral_c.button_pressed:
		r["ephemeral"] = true
	if top_c.button_pressed:
		r["starts_on_top"] = true
	var fx := []
	for row in _effect_rows:
		fx.append(_read_effect(row))
	r["effects"] = fx
	var steps = _animation_steps()
	if steps != null:
		r["animation"] = steps[0]
		r["animation_fast"] = steps[1]
	if _editing != "":
		# what the form has no field for stays as dominoes.gd has it
		if _anim_key() == "keep":
			for key in ["animation", "animation_fast"]:
				if _orig.has(key):
					r[key] = _orig[key]
		if _orig.has("levels"):
			r["levels"] = _orig["levels"]
	return r


func _read_effect(row: Dictionary) -> Dictionary:
	var e := {"type": row.type.get_item_text(row.type.selected)}
	var sc: String = row.scaling.get_item_text(row.scaling.selected)
	if sc != NO_NUMBER:
		e["scaling"] = sc
		match sc:
			"linear", "rounded":
				e["per_pip"] = _num(row.a.value)
				e["plus"] = _num(row.b.value)
			"divided_up", "divided_down":
				e["pips_per_point"] = _num(row.a.value)
				e["plus"] = _num(row.b.value)
			"fixed":
				e["amount"] = _num(row.b.value)
	if row.hits.value > 0:
		e["hits"] = int(row.hits.value)
	var used: String = row.used.get_item_text(row.used.selected)
	if used != DEFAULT_PIPS:
		e["pips_used"] = used
	for token in str(row.extra.text).split(","):
		var kv := token.split("=", true, 1)
		if kv.size() == 2 and kv[0].strip_edges() != "":
			e[kv[0].strip_edges()] = _parse_value(kv[1].strip_edges())
	return e


## Text from the extras field: 2 is a number, true / false are booleans, anything else is text.
func _parse_value(s: String):
	if s.is_valid_int():
		return s.to_int()
	if s.is_valid_float():
		return s.to_float()
	if s == "true" or s == "false":
		return s == "true"
	return s


## A whole number stays a whole number (the spin boxes give floats).
func _num(v: float):
	var r := roundf(v * 100.0) / 100.0          # (the spin boxes work in hundredths)
	return int(r) if is_equal_approx(r, roundf(r)) else r


func _anim_key():
	return ANIMATIONS[anim_o.get_item_text(anim_o.selected)]


## [steps, fast steps] for the chosen animation, or null for automatic.
func _animation_steps():
	match _anim_key():
		"melee":
			return [Actions.ATTACK.duplicate(true), Actions.ATTACK_QUICK.duplicate(true)]
		"melee_fx":
			var fx_name := fx_e.text.strip_edges()
			var steps := [["move_to_enemy", 24], "slash"]
			if fx_name != "":
				steps.append(["fx", fx_name, {"wait": 8}])
			steps.append_array(["damage_enemy", "return_to_base"])
			return [steps, Actions.ATTACK_QUICK.duplicate(true)]
		"cast":
			return [Actions.SKILL.duplicate(true), Actions.SKILL_QUICK.duplicate(true)]
		"summon":
			return [Actions.SUMMON.duplicate(true), Actions.SUMMON_QUICK.duplicate(true)]
	return null


# ---------- preview, copy, save ----------

func _build_preview() -> void:
	var l := Label.new()
	l.text = "Preview"
	l.theme_type_variation = &"HeadingText"
	preview_box.add_child(l)
	card_holder = VBoxContainer.new()
	preview_box.add_child(card_holder)
	problems_l = RichTextLabel.new()
	problems_l.bbcode_enabled = true
	problems_l.fit_content = true
	problems_l.scroll_active = false
	problems_l.custom_minimum_size = Vector2(300, 0)
	preview_box.add_child(problems_l)


func _on_any(_x = null) -> void:
	_refresh()


## The problems of the form's row, with the preview card for it.
func _refresh() -> Array:
	if _game == null:
		return []
	var row := read_row()
	var errs := DominoSchema.validate(row)
	if _editing == "" and Dominoes.index_of(str(row.name)) >= 0:
		errs.append("a domino called \"%s\" already exists" % row.name)
	for c in card_holder.get_children():
		card_holder.remove_child(c)
		c.queue_free()
	if errs.is_empty():
		var data = Dominoes.make_data(Dominoes.TY.size(), DominoSchema.to_row(row))
		var d = load("res://scripts/domino.gd").new(data)
		var info = load("res://scenes/domino_info.tscn").instantiate()
		info.links_open_popup = false
		card_holder.add_child(info)        # (in the tree first: the card finds its labels when it is ready)
		info.show_domino(_game, d)
		problems_l.text = "[color=#80e080]Looks fine.[/color]"
	else:
		problems_l.text = "[color=#ff8080]" + "\n".join(PackedStringArray(errs)) + "[/color]"
	copy_b.disabled = not errs.is_empty()
	save_b.disabled = not errs.is_empty() or not OS.has_feature("editor")
	return errs


func _on_copy() -> void:
	var row := read_row()
	DisplayServer.clipboard_set(DominoSchema.row_text(row))
	if _editing != "":
		result_l.text = "Copied. In dominoes.gd, replace the whole entry named \"%s\" with it." % _editing
	else:
		result_l.text = "Copied. Paste it into CATALOGUE in dominoes.gd, above the line \"NEW DOMINOES GO ABOVE THIS LINE\"."


func _on_save() -> void:
	var errs := _refresh()
	if not errs.is_empty():
		return
	var row := read_row()
	var problem := DominoSchema.save_to_file(row, _editing)
	if problem != "":
		result_l.text = problem
		return
	result_l.text = "Saved \"%s\" into scripts/dominoes.gd. Restart the game to play with it." % row.name
	if _editing == "":
		# it is in the file now: the next Save replaces that entry instead of adding it a second time
		_editing = str(row.name)
		_orig = row
		title_l.text = "Edit a domino: " + _editing
		name_e.editable = false


# ---------- small builders ----------

func _labelled(text: String, c: Control) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(110, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(l)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL if c is LineEdit or c is VBoxContainer else c.size_flags_horizontal
	row.add_child(c)
	return row


func _option(items: Array, selected) -> OptionButton:
	var o := OptionButton.new()
	for i in items.size():
		o.add_item(str(items[i]))
		if str(items[i]) == str(selected):
			o.select(i)
	return o


func _spin(lo: float, hi: float, step: float, value: float) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(80, 0)
	s.value_changed.connect(_on_any)
	return s


func _check(text: String) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.toggled.connect(_on_any)
	return c


func _button(text: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(110, 34)
	if fn.is_valid():
		b.pressed.connect(fn)
	return b
