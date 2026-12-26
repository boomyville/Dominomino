extends CanvasLayer
## "Create a domino" / "Edit a domino": a window for making or changing a domino without writing the table by hand. Drop-downs and fields on the left, the
## card as it will look on the right (with anything wrong in red). Save writes the entry into dominoes.gd, above the marker line
## after Garbage; that only works when the game runs from the Godot editor (a running game cannot write into res://).
## Copy puts the same text on the clipboard. A new domino is in the game the next time it starts.
## Edit mode (open(game, "Slash"), or the Edit button in the library): the form starts as that domino, the name is locked and Save
## replaces its entry in dominoes.gd. What the form has no field for ("levels", a hand-written animation) is kept as it was.
## The Help button opens a long text on how to make a domino with several effects (domino_help.gd).
## "Edit as text" shows the whole entry (a list per level for what changes) written like dominoes.gd, to type in and Apply; "Write out
## levels" adds the levels the game would work out to it, ready to change. "Random" rolls a new domino from a rarity,
## attack / skill and two pips (domino_random.gd), upgrades and downgrade included, for you to name and Save.
##
## It is a CanvasLayer in the root of the scene tree, like the domino modal (DominoCreator.of(tree)). The form reads and writes
## the readable row format of dominoes.gd, see domino_schema.gd.

const EffectFactory = preload("res://scripts/effects/effect_factory.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const ScrollPager = preload("res://scripts/scroll_pager.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Actions = preload("res://scripts/anim/actions.gd")
const DominoHelp = preload("res://scripts/domino_help.gd")
const DominoData = preload("res://scripts/domino_data.gd")
const Upgrades = preload("res://scripts/upgrades.gd")
const DominoRandom = preload("res://scripts/domino_random.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")
const CategoryEdit = preload("res://scripts/category_edit.gd")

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
const PIP_MODES := ["Fixed", "Unstable (rolled each battle)", "Volatile (rolled each turn)", "? (wild)", "X (dead)"]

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
# Levels. The form shows one level at a time: _view 1 is the base domino, 0 the downgrade, 2 and up the upgrades.
var level_o: OptionButton
var level_custom: CheckBox      # "write this level by hand" (without it the game works the level out by itself)
var level_note: Label
var fields_box: VBoxContainer   # everything of the domino itself (the rest of the form is above it)
var _level_ids := [1]           # the level of each item of level_o
var _view := 1
var _base := {}                 # the readable row of the base domino while another level is shown
var _levels := {}               # level number -> the keys of that level which differ from the base (readable)
var _keep_anim := {}            # the "animation" keys of the domino as loaded, for the "keep" choice

var name_e: LineEdit
var rarity_o: OptionButton
var tier_row: HBoxContainer
var tier_o: OptionButton
var pip_mode := []              # OptionButton for each pip
var pip_lo := []                # SpinBox
var pip_hi := []                # SpinBox (only for a range)
var pip_to := []                # the "to" label between them
var condition_o: OptionButton
var cond_x: SpinBox             # the X of a condition with a number in its name (played_X_or_more_this_turn)
var cond_y: SpinBox             # the pip Y of X_or_more_Y_pips_in_hand / no_Y_pips_in_hand
var ephemeral_c: CheckBox
var contact_c: CheckBox
var complexity_o: OptionButton
var category_c := {}            # category -> CheckBox (every category but contact / non-contact, see contact_c)
var retired_c: CheckBox
var _cats_mode := true          # the row has "categories" (a row written the old way has only "contact": false for a ranged attack)
var top_c: CheckBox
var bottom_c: CheckBox
var short_e: LineEdit
var long_e: LineEdit
var effects_box: VBoxContainer
var anim_o: OptionButton
var fx_e: LineEdit
var _game = null
var _effect_rows := []          # {"box": Control, "type", "scaling", "a", "b", "hits", "used", "extra", "a_l", "b_l"}
# "Edit as text": the whole entry (with "levels") written like dominoes.gd, to read or change in one go.
var text_b: Button              # shows / hides the text box
var text_holder: VBoxContainer
var text_e: TextEdit
var _text_dirty := false        # the text was typed in: the form no longer rewrites it until Apply or Reset
var _shown_text := ""           # what the form last wrote into the text box
# "Random domino": the small window with its choices.
var rand_holder: Control
var rand_rarity: OptionButton
var rand_type: OptionButton
var rand_pips := []             # two SpinBoxes
var rand_levels: CheckBox
var rand_cond: CheckBox
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "DominoCreator"
	layer = 121
	holder = Control.new()
	holder.theme = UiThemes.build()
	holder.visible = false
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	shade = ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.7)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(shade)
	# The window fills the screen (the game is only 960 x 540): the header with the buttons stays on top, the form scrolls.
	var frame := MarginContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 8)
	holder.add_child(frame)
	var panel := PanelContainer.new()
	frame.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	panel.add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	margin.add_child(outer)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	outer.add_child(head)
	title_l = Label.new()
	title_l.text = "Create a domino"
	title_l.theme_type_variation = &"HeadingText"
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_l.clip_text = true
	head.add_child(title_l)
	save_b = _button("Save", _on_save)
	save_b.tooltip_text = "Write the domino into scripts/dominoes.gd (only when the game runs from the Godot editor)"
	head.add_child(save_b)
	copy_b = _button("Copy entry", _on_copy)
	head.add_child(copy_b)
	var rand_b := _button("Random", _open_random)
	rand_b.tooltip_text = "Make a random domino: you pick rarity, attack / skill and pips, the rest is rolled"
	head.add_child(rand_b)
	head.add_child(_button("Help", _open_help))
	head.add_child(_button("Close", close))
	result_l = Label.new()
	result_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_l.visible = false
	outer.add_child(result_l)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	outer.add_child(cols)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)
	ScrollPager.attach(scroll)
	form = VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 6)
	scroll.add_child(form)
	var side_scroll := ScrollContainer.new()
	side_scroll.custom_minimum_size = Vector2(290, 0)
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(side_scroll)
	ScrollPager.attach(side_scroll)
	preview_box = VBoxContainer.new()
	preview_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_box.add_theme_constant_override("separation", 8)
	side_scroll.add_child(preview_box)
	_build_form()
	_build_preview()
	_build_help()
	_build_random()
	_rng.randomize()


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
	holder.theme = UiThemes.build()
	_game = game if game != null else load("res://scripts/game.gd").new()
	help_holder.visible = false
	rand_holder.visible = false
	_fill_load_list()
	holder.visible = true
	start(edit_name)
	name_e.grab_focus()


## Start a new domino ("") or the editing of one (its name).
func start(edit_name: String = "") -> void:
	_say("")
	save_b.tooltip_text = "" if OS.has_feature("editor") else "Only works when the game runs from the Godot editor"
	var row := catalogue_row(edit_name) if edit_name != "" else {}
	if edit_name != "" and row.is_empty():
		_say("There is no domino called \"%s\"." % edit_name)
		edit_name = ""
	_editing = edit_name
	title_l.text = "Edit a domino: " + edit_name if edit_name != "" else "Create a domino"
	var at := 0
	for i in load_o.item_count:
		if edit_name != "" and load_o.get_item_text(i) == edit_name:
			at = i
	load_o.select(at)
	_reset_form()
	_levels = {}
	_view = 1
	if edit_name != "":
		_load_row(row)
		for k in row.get("levels", {}):
			_levels[int(k)] = row["levels"][k]
	_fill_levels()
	_base = read_form()
	_text_dirty = false
	_apply_view()


## The readable row of a domino in dominoes.gd (a copy), {} if there is none of that name.
func catalogue_row(name_: String) -> Dictionary:
	for r in Dominoes.CATALOGUE:
		if r.get("name", "") == name_:
			var row: Dictionary = DominoSchema.expand(r).duplicate(true)      # lists per level -> base + "levels"
			if CategoryEdit.saved.has(name_):
				row["categories"] = CategoryEdit.saved[name_].duplicate()
			return row
	return {}


func _fill_load_list() -> void:
	load_o.clear()
	load_o.add_item("(new domino)")
	for r in Dominoes.CATALOGUE:
		load_o.add_item(str(r.get("name", "?")))


## A line of feedback under the header (an empty one hides it).
func _say(text: String) -> void:
	result_l.text = text
	result_l.visible = text != ""


func is_open() -> bool:
	return holder.visible


func close() -> void:
	holder.visible = false


func _input(event: InputEvent) -> void:
	if holder.visible and event.is_action_pressed("ui_cancel"):
		if help_holder.visible:
			help_holder.visible = false
		elif rand_holder.visible:
			rand_holder.visible = false
		else:
			close()
		get_viewport().set_input_as_handled()


# ---------- the form ----------

func _build_form() -> void:
	load_o = OptionButton.new()
	load_o.item_selected.connect(func(i: int): start("" if i == 0 else load_o.get_item_text(i)))
	form.add_child(_labelled("Edit existing", load_o))
	_build_text_panel()

	level_o = OptionButton.new()
	level_o.item_selected.connect(func(i: int): _switch_level(_level_ids[i]))
	level_custom = CheckBox.new()
	level_custom.text = "Write this level by hand"
	level_custom.toggled.connect(_on_custom_toggled)
	var lv_row := HBoxContainer.new()
	lv_row.add_theme_constant_override("separation", 8)
	lv_row.add_child(level_o)
	lv_row.add_child(level_custom)
	level_custom.visible = false
	form.add_child(_labelled("Level", lv_row))
	level_note = Label.new()
	level_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	level_note.visible = false
	form.add_child(level_note)
	form.add_child(HSeparator.new())
	fields_box = VBoxContainer.new()
	fields_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fields_box.add_theme_constant_override("separation", 6)
	form.add_child(fields_box)
	name_e = LineEdit.new()
	name_e.placeholder_text = "Name, e.g. Flame Jab"
	name_e.text_changed.connect(_on_any)
	fields_box.add_child(_labelled("Name", name_e))

	rarity_o = _option(DominoSchema.RARITY.keys(), "common")
	tier_o = _option(["common", "uncommon", "rare"], "common")
	rarity_o.item_selected.connect(func(_i): _fill_levels())
	tier_o.item_selected.connect(func(_i): _fill_levels())
	var rr := HBoxContainer.new()
	rr.add_theme_constant_override("separation", 8)
	rr.add_child(rarity_o)
	tier_row = HBoxContainer.new()
	var tl := Label.new()
	tl.text = "weapon strength"
	tier_row.add_child(tl)
	tier_row.add_child(tier_o)
	rr.add_child(tier_row)
	fields_box.add_child(_labelled("Rarity", rr))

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
		fields_box.add_child(_labelled("Left pip" if i == 0 else "Right pip", row))

	condition_o = _option(DominoSchema.CONDITION.keys() + DominoSchema.PATTERNS.keys(), "always")
	condition_o.item_selected.connect(func(_i): _cond_vis())
	cond_x = _spin(0, 5, 1, 1)
	cond_x.allow_greater = true        # the arrows go 0 to 5, a bigger X can be typed (or written in dominoes.gd)
	cond_x.prefix = "X"
	cond_x.tooltip_text = "X in the condition's name"
	cond_y = _spin(0, 6, 1, 6)
	cond_y.prefix = "pip"
	cond_y.tooltip_text = "Y in the condition's name: the pip"
	var cond_row := HBoxContainer.new()
	cond_row.add_theme_constant_override("separation", 6)
	cond_row.add_child(condition_o)
	cond_row.add_child(cond_x)
	cond_row.add_child(cond_y)
	fields_box.add_child(_labelled("Can be played", cond_row))
	_cond_vis()
	complexity_o = _plain_option(["automatic", "1", "2", "3", "4"], "automatic")
	complexity_o.item_selected.connect(_on_any)
	fields_box.add_child(_labelled("Complexity", complexity_o))
	var flags := VBoxContainer.new()      # stacked: side by side they made the window wider than the screen
	ephemeral_c = _check("Ephemeral (discarded at the end of the turn)")
	top_c = _check("Starts on top of the stack")
	bottom_c = _check("Starts on the bottom of the stack")
	contact_c = _check("Contact attack (category: Thorns hurt the attacker)")
	contact_c.set_pressed_no_signal(true)
	retired_c = _check("Retired (out of the game: never offered, kept so saves still load)")
	flags.add_child(contact_c)
	var cat_grid := GridContainer.new()      # 3 across keeps the window narrow
	cat_grid.columns = 3
	for c in DominoSchema.CATEGORIES:
		if c == "contact" or c == "non-contact":
			continue
		var box := _check(c)
		box.toggled.connect(func(_on): _cats_mode = true)
		category_c[c] = box
		cat_grid.add_child(box)
	flags.add_child(retired_c)
	flags.add_child(ephemeral_c)
	flags.add_child(top_c)
	flags.add_child(bottom_c)
	fields_box.add_child(_labelled("Options", flags))
	fields_box.add_child(_labelled("Categories", cat_grid))
	short_e = LineEdit.new()
	short_e.placeholder_text = "optional, e.g. {0}{damage}"
	short_e.text_changed.connect(_on_any)
	fields_box.add_child(_labelled("Short text", short_e))
	long_e = LineEdit.new()
	long_e.placeholder_text = "optional, e.g. Deal {0} damage."
	long_e.text_changed.connect(_on_any)
	fields_box.add_child(_labelled("Long text", long_e))

	var eh := HBoxContainer.new()
	var el := Label.new()
	el.text = "Effects"
	el.theme_type_variation = &"HeadingText"
	el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eh.add_child(el)
	eh.add_child(_button("Add effect", func():
		_add_effect()
		_on_any()))
	fields_box.add_child(eh)
	effects_box = VBoxContainer.new()
	effects_box.add_theme_constant_override("separation", 6)
	fields_box.add_child(effects_box)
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
	fields_box.add_child(_labelled("Animation", ar))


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
	var b_s := _spin(-20, 999, 1, float(preset.get("plus", preset.get("amount", 0))))
	var hits_l := Label.new()
	hits_l.text = "hits"
	var hits_s := _spin(0, 99, 1, float(preset.get("hits", 0)))
	for c in [a_l, a_s, b_l, b_s, hits_l, hits_s]:
		r2.add_child(c)
	v.add_child(r2)
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 6)
	var ul := Label.new()
	ul.text = "number comes from"
	var used_o := _option([DEFAULT_PIPS] + DominoSchema.PIPS_USED.keys(), str(preset.get("pips_used", DEFAULT_PIPS)))
	var extra := LineEdit.new()
	extra.placeholder_text = "extras: key=value, key=value (domino=Throwing Knife, where=board...)"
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
	scaling_o.item_selected.connect(labels)        # (type_o and used_o refresh the form already: _option connects them)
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
	var range_: bool = pip_mode[i].selected in [1, 2]
	pip_lo[i].visible = pip_mode[i].selected < 3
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
	_set_condition("always")
	ephemeral_c.set_pressed_no_signal(false)
	contact_c.set_pressed_no_signal(true)
	for c in category_c:
		category_c[c].set_pressed_no_signal(false)
	retired_c.set_pressed_no_signal(false)
	_cats_mode = true
	complexity_o.select(0)
	top_c.set_pressed_no_signal(false)
	bottom_c.set_pressed_no_signal(false)
	short_e.text = ""
	long_e.text = ""
	for row in _effect_rows:
		effects_box.remove_child(row.box)
		row.box.queue_free()
	_effect_rows.clear()
	_add_effect()
	_select(anim_o, AUTOMATIC)
	anim_o.set_item_disabled(anim_o.item_count - 1, true)       # "keep" only makes sense for a domino that has an animation
	_keep_anim = {}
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
		elif x is String:
			pip_mode[i].select(3 if x == "?" else 4)
		else:
			pip_mode[i].select(0)
			pip_lo[i].set_value_no_signal(x)
		_pip_vis(i)
	_set_condition(str(r.get("condition", "always")))
	ephemeral_c.set_pressed_no_signal(r.get("ephemeral", false))
	complexity_o.select(int(r.get("complexity", 0)))
	_cats_mode = r.has("categories")
	if _cats_mode:
		contact_c.set_pressed_no_signal(r["categories"].has("contact"))
	else:
		contact_c.set_pressed_no_signal(r.get("contact", true))
	for c in category_c:
		category_c[c].set_pressed_no_signal(r.get("categories", []).has(c))
	retired_c.set_pressed_no_signal(r.get("retired", false))
	top_c.set_pressed_no_signal(r.get("starts_on_top", false))
	bottom_c.set_pressed_no_signal(r.get("starts_on_bottom", false))
	short_e.text = str(r.get("short_text", ""))
	long_e.text = str(r.get("long_text", ""))
	for row in _effect_rows:
		effects_box.remove_child(row.box)
		row.box.queue_free()
	_effect_rows.clear()
	for e in r.get("effects", []):
		_add_effect(e)
	_keep_anim = {}
	for key in ["animation", "animation_fast"]:
		if r.has(key):
			_keep_anim[key] = r[key]
	if r.has("animation"):
		_select(anim_o, KEEP)
		anim_o.set_item_disabled(anim_o.item_count - 1, false)
	else:
		_select(anim_o, AUTOMATIC)
		anim_o.set_item_disabled(anim_o.item_count - 1, true)
	fx_e.visible = false


## Show a readable condition: a fixed one as it is, one with a number as its pattern plus the X (and Y) boxes.
func _set_condition(cond: String) -> void:
	var base := DominoSchema.CONDITION.size() + DominoSchema.PATTERNS.size()
	while condition_o.item_count > base:       # a typed-in name added below by an earlier domino
		condition_o.remove_item(condition_o.item_count - 1)
	var pattern := DominoSchema.pattern_of(cond)
	if DominoSchema.STATUS_PATTERNS.has(pattern):
		# Status conditions are not in the drop-down; a domino that has one shows it as it is written, kept unchanged.
		condition_o.add_item(cond)
		condition_o.select(condition_o.item_count - 1)
	elif pattern == "":
		_select(condition_o, cond)
	else:
		_select(condition_o, pattern)
		var v := DominoSchema.pattern_values(pattern, cond)
		cond_x.set_value_no_signal(v.get("X", cond_x.value))
		cond_y.set_value_no_signal(v.get("Y", cond_y.value))
	_cond_vis()


## The condition as the form has it, its number filled in ("played_3_or_more_this_turn").
func _condition_name() -> String:
	var t := condition_o.get_item_text(condition_o.selected)
	if DominoSchema.PATTERNS.has(t):
		return DominoSchema.fill_pattern(t, {"X": int(cond_x.value), "Y": int(cond_y.value)})
	return t


func _cond_vis() -> void:
	var t := condition_o.get_item_text(condition_o.selected)
	cond_x.visible = t.contains("X")
	cond_y.visible = t.contains("Y")


func _select(o: OptionButton, text: String) -> void:
	for i in o.item_count:
		if o.get_item_text(i) == text:
			o.select(i)
			return


# ---------- levels ----------

## The highest level of the domino as the form has it now (its rarity, or the strength of a weapon).
func _max_level() -> int:
	var rar := rarity_o.get_item_text(rarity_o.selected)
	var key: String = DominoSchema.RARITY.get(rar, "c")
	if rar == "weapon" or rar == "token":          # (a token has its own strength too: Throwing Knife is "uncommon")
		key = DominoSchema.RARITY.get(tier_o.get_item_text(tier_o.selected), "c")
	return DominoData.MAX_LEVEL.get(key, 1)


## The Level drop-down for the rarity: the base domino, the downgrade (0) and the upgrades. A domino with one level has no choice.
func _fill_levels() -> void:
	var top := _max_level()
	level_o.clear()
	_level_ids = [1]
	level_o.add_item("Base domino (level 1)")
	var legendary: bool = DominoSchema.RARITY.get(rarity_o.get_item_text(rarity_o.selected), "") == "l"
	if top > 1 or legendary:          # same rule as DominoData.lowest_level(): a legendary can be downgraded
		_level_ids.append(0)
		level_o.add_item("Downgrade (level 0)")
	for lv in range(2, top + 1):
		_level_ids.append(lv)
		level_o.add_item("Upgrade (level %d)" % lv)
	level_o.disabled = _level_ids.size() <= 1
	for k in _levels.keys():
		if not _level_ids.has(k):
			_levels.erase(k)        # a level this rarity does not have any more
	level_o.select(maxi(_level_ids.find(_view), 0))


## Leave the level being shown: keep what the form says as the base domino or as the changes of that level.
func _commit_view() -> void:
	if _view == 1:
		_base = read_form()
	elif level_custom.button_pressed:
		_levels[_view] = _diff(read_form(), _base)
	else:
		_levels.erase(_view)


func _switch_level(level: int) -> void:
	_commit_view()
	_view = level
	_apply_view()


## Show _view in the form: the base domino, or the base with the changes of that level on top.
func _apply_view() -> void:
	var on_base := _view == 1
	level_o.select(maxi(_level_ids.find(_view), 0))
	level_custom.visible = not on_base
	level_note.visible = not on_base
	var custom := _levels.has(_view)
	if on_base:
		_load_row(_base)
	else:
		level_custom.set_pressed_no_signal(custom)
		# a level written by hand: the base with its changes; otherwise what the game works out (shown, not editable)
		_load_row(_merge(_base, _levels[_view]) if custom else _generated(_view))
	_level_note_text(custom)
	_enable(fields_box, on_base or custom)
	# what makes it this domino is the same on every level
	name_e.editable = on_base and _editing == ""
	rarity_o.disabled = not on_base
	tier_o.disabled = not on_base
	anim_o.disabled = not on_base
	fx_e.editable = on_base
	_refresh()


func _level_note_text(custom: bool) -> void:
	var what: String = "the downgrade" if _view == 0 else "level %d" % _view
	if custom:
		level_note.text = "You write %s. Change what should be different from the base domino; the rest stays as the base has it." % what
	else:
		level_note.text = "The game works %s out by itself from the base domino (see upgrades.gd); this is what it makes. Saving writes it into the entry like this. Tick the box to change it: you start from what the game makes." % what


func _on_custom_toggled(on: bool) -> void:
	if on:
		_levels[_view] = _diff(_generated(_view), _base)     # start from what the game would make
		_load_row(_merge(_base, _levels[_view]))
	else:
		_levels.erase(_view)
		_load_row(_generated(_view))
	_level_note_text(on)
	_enable(fields_box, on)
	name_e.editable = false
	rarity_o.disabled = true
	tier_o.disabled = true
	anim_o.disabled = true
	fx_e.editable = false
	_refresh()


## The base row with the keys of a level on top of it.
func _merge(base: Dictionary, patch: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for k in patch:
		out[k] = patch[k].duplicate(true) if patch[k] is Array or patch[k] is Dictionary else patch[k]
	return out


## The readable row the game works out for a level of the base domino (upgrades.gd). The base itself while the base has a
## problem (a level cannot be worked out from a broken row).
func _generated(level: int) -> Dictionary:
	if not DominoSchema.validate(_base).is_empty():
		return _base.duplicate(true)
	var row := DominoSchema.to_row(_base)
	row.erase("levels")
	if str(row.get("n", "")) == "":
		row["n"] = "?"
	var out := DominoSchema.from_row(Upgrades.level_row(row, level))
	out["name"] = _base.get("name", "")
	return out


## Load a whole readable row (with "levels") into the form, as the base domino.
func _load_whole(row: Dictionary) -> void:
	_reset_form()
	_levels = {}
	for k in row.get("levels", {}):
		_levels[int(k)] = row["levels"][k].duplicate(true)
	var base := row.duplicate(true)
	base.erase("levels")
	_view = 1
	_load_row(base)
	_fill_levels()
	_base = read_form()
	_text_dirty = false
	_apply_view()


## The keys of a level's row that differ from the base row.
func _diff(level: Dictionary, base: Dictionary) -> Dictionary:
	return DominoSchema.level_diff(level, base)


## Switch the inputs under a node on or off.
func _enable(node: Node, on: bool) -> void:
	for c in node.get_children():
		if c is SpinBox:
			c.editable = on
		elif c is LineEdit:
			c.editable = on
		elif c is BaseButton:
			c.disabled = not on
		_enable(c, on)


# ---------- the entry as text ----------

func _build_text_panel() -> void:
	text_b = _button("Edit as text", func(): _show_text(not text_holder.visible))
	text_b.tooltip_text = "The whole entry, levels included, written like dominoes.gd"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(text_b)
	var hint := Label.new()
	hint.text = "Read or type the whole entry, upgrades included"
	hint.modulate.a = 0.75
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hint)
	form.add_child(row)
	text_holder = VBoxContainer.new()
	text_holder.visible = false
	text_holder.add_theme_constant_override("separation", 4)
	form.add_child(text_holder)
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "Written exactly like an entry in dominoes.gd. A value that changes with the level is a list with one entry per level, starting at level 0: \"amount\": [5, 7, 10]. null leaves it out on that level, and \"type\": [null, \"end_turn\", null] gives only level 1 that effect. When the ORDER of effects changes, \"effects\" holds a whole list for each level instead. Every level is written; one you did not write by hand gets what the game works out. Apply puts the text into the form."
	text_holder.add_child(note)
	text_e = TextEdit.new()
	text_e.custom_minimum_size = Vector2(0, 260)
	text_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text_e.text_changed.connect(func(): _text_dirty = text_e.text != _shown_text)
	text_holder.add_child(text_e)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	var apply_b := _button("Apply text", _apply_text)
	apply_b.tooltip_text = "Put the text into the form (the preview shows any problem)"
	buttons.add_child(apply_b)
	var reset_b := _button("Reset from form", func():
		_text_dirty = false
		_fill_text())
	reset_b.tooltip_text = "Throw away what you typed and show the form again"
	buttons.add_child(reset_b)
	var gen_b := _button("Write out levels", _write_out_levels)
	gen_b.tooltip_text = "Tick every level as written by hand, starting from what the game works out, ready to change"
	buttons.add_child(gen_b)
	text_holder.add_child(buttons)


func _show_text(on: bool) -> void:
	text_holder.visible = on
	text_b.text = "Hide text" if on else "Edit as text"
	if on:
		_text_dirty = false
		_fill_text()


## The text box shows the form (unless something was typed in it that is not applied yet).
func _fill_text() -> void:
	if text_e == null or not text_holder.visible or _text_dirty:
		return
	_shown_text = DominoSchema.row_text(read_row()).replace("\n\t", "\n").trim_prefix("\t").trim_suffix(",")
	if text_e.text == _shown_text:
		return
	var scroll := text_e.scroll_vertical
	text_e.text = _shown_text
	text_e.scroll_vertical = scroll


func _apply_text() -> void:
	var got := DominoSchema.parse_text(text_e.text)
	if got.has("error"):
		_say(got.error)
		return
	var row: Dictionary = got.row
	var errs := DominoSchema.validate(row)
	if not errs.is_empty():
		_say("Not applied: " + "; ".join(PackedStringArray(errs)))
		return
	var note := ""
	if _editing != "" and str(row.get("name", "")) != _editing:
		row["name"] = _editing
		note = " The name stays \"%s\" while editing (pick \"(new domino)\" to make a copy under another name)." % _editing
	_load_whole(DominoSchema.expand(row))
	_say("Text applied." + note)


## Every level the form does not spell out yet, as the game would work it out, into "levels" (so it can be changed).
func _write_out_levels() -> void:
	_commit_view()
	if not DominoSchema.validate(_base).is_empty():
		_say("Fix the base domino first: its levels cannot be worked out while it has a problem.")
		return
	var added := 0
	for lv in _level_ids:
		if lv != 1 and not _levels.has(lv):
			_levels[lv] = _diff(_generated(lv), _base)
			added += 1
	if added == 0:
		_say("Every level is already written out." if _level_ids.size() > 1 else "This rarity has no other levels.")
		return
	_text_dirty = false
	_apply_view()
	_say("Wrote out %d level(s). Change them in the text, or pick a level above." % added)


# ---------- the random domino window ----------

func _build_random() -> void:
	rand_holder = Control.new()
	rand_holder.visible = false
	rand_holder.mouse_filter = Control.MOUSE_FILTER_STOP
	rand_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(rand_holder)
	var shade2 := ColorRect.new()
	shade2.color = Color(0.0, 0.0, 0.0, 0.6)
	shade2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade2.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			rand_holder.visible = false)
	rand_holder.add_child(shade2)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rand_holder.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	var t := Label.new()
	t.text = "Random domino"
	t.theme_type_variation = &"HeadingText"
	box.add_child(t)
	var about := Label.new()
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.text = "Pick these; the effects, numbers, upgrades and downgrade are rolled. It goes into the form as a new domino: give it a name, change what you like, then Save."
	box.add_child(about)
	rand_rarity = _plain_option(DominoRandom.RARITIES, "common")
	box.add_child(_labelled("Rarity", rand_rarity))
	rand_type = _plain_option(DominoRandom.TYPES, "attack")
	box.add_child(_labelled("Type", rand_type))
	var pr := HBoxContainer.new()
	pr.add_theme_constant_override("separation", 8)
	for i in 2:
		var sp := SpinBox.new()
		sp.min_value = 0
		sp.max_value = 6
		sp.step = 1
		sp.value = 2 if i == 0 else 3
		sp.custom_minimum_size = Vector2(80, 0)
		rand_pips.append(sp)
		pr.add_child(sp)
	box.add_child(_labelled("Pips", pr))
	rand_levels = CheckBox.new()
	rand_levels.text = "Roll the upgrades and the downgrade too (off: the game works them out)"
	rand_levels.button_pressed = true
	box.add_child(rand_levels)
	rand_cond = CheckBox.new()
	rand_cond.text = "May add a play condition"
	rand_cond.button_pressed = true
	box.add_child(rand_cond)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.add_child(_button("Generate", _generate_random))
	row.add_child(_button("Cancel", func(): rand_holder.visible = false))
	box.add_child(row)


func _open_random() -> void:
	# start from what the form has, so "Random" again after a roll keeps your choices
	var rar := rarity_o.get_item_text(rarity_o.selected)
	if DominoRandom.RARITIES.has(rar):
		_select(rand_rarity, rar)
	rand_holder.visible = true


func _generate_random() -> void:
	var rarity := rand_rarity.get_item_text(rand_rarity.selected)
	var type := rand_type.get_item_text(rand_type.selected)
	var row := DominoRandom.generate(rarity, type, int(rand_pips[0].value), int(rand_pips[1].value),
			{"levels": rand_levels.button_pressed, "condition": rand_cond.button_pressed}, _rng)
	row["name"] = DominoRandom.random_name(type, _rng, func(n: String): return Dominoes.index_of(n) >= 0)
	rand_holder.visible = false
	start("")
	_load_whole(row)
	_say("Random %s %s made. Change the name (and anything else), then Save to add it to dominoes.gd. Random again to roll another." % [rarity, type])
	name_e.grab_focus()
	name_e.select_all()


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
	var center := MarginContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		center.add_theme_constant_override("margin_" + side, 28)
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
	help_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	help_text.text = DominoHelp.TEXT
	box.add_child(help_text)
	var close_h := _button("Close help", func(): help_holder.visible = false)
	close_h.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(close_h)


func _open_help() -> void:
	help_holder.visible = true
	help_text.scroll_to_line(0)


# ---------- reading the form ----------

## The whole domino as readable row, with its levels: the form (of whichever level is shown) and the levels written by hand.
func read_row() -> Dictionary:
	var base: Dictionary = read_form() if _view == 1 else _base.duplicate(true)
	var patches := _levels.duplicate(true)
	if _view != 1:
		if level_custom.button_pressed:
			patches[_view] = _diff(read_form(), base)
		else:
			patches.erase(_view)
	if not patches.is_empty():
		var ordered := {}
		var ids := patches.keys()
		ids.sort()
		for id in ids:
			ordered[str(id)] = patches[id]
		base["levels"] = ordered
	return base


## The readable row the form shows (one level of the domino, no "levels" key).
func read_form() -> Dictionary:
	var r := {"name": name_e.text.strip_edges()}
	var rarity := rarity_o.get_item_text(rarity_o.selected)
	r["rarity"] = rarity
	tier_row.visible = rarity == "weapon" or rarity == "token"
	if rarity == "weapon" or rarity == "token":
		r["weapon_tier"] = tier_o.get_item_text(tier_o.selected)
	var pips := []
	for i in 2:
		var lo := int(pip_lo[i].value)
		var hi := int(pip_hi[i].value)
		match pip_mode[i].selected:
			1: pips.append({"unstable": [lo, hi]})
			2: pips.append({"volatile": [lo, hi]})
			3: pips.append("?")
			4: pips.append("X")
			_: pips.append(lo)
	r["pips"] = pips
	if complexity_o.selected > 0:
		r["complexity"] = complexity_o.selected
	r["condition"] = _condition_name()
	if short_e.text != "":
		r["short_text"] = short_e.text
	if long_e.text != "":
		r["long_text"] = long_e.text
	if ephemeral_c.button_pressed:
		r["ephemeral"] = true
	if retired_c.button_pressed:
		r["retired"] = true
	if top_c.button_pressed:
		r["starts_on_top"] = true
	if bottom_c.button_pressed:
		r["starts_on_bottom"] = true
	var fx := []
	for row in _effect_rows:
		fx.append(_read_effect(row))
	r["effects"] = fx
	if _cats_mode:
		var cats := []
		if contact_c.button_pressed:
			cats.append("contact")
		elif _row_attacks(r):
			cats.append("non-contact")
		for c in category_c:
			if category_c[c].button_pressed:
				cats.append(c)
		r["categories"] = cats
	elif not contact_c.button_pressed:
		r["contact"] = false
	var steps = _animation_steps()
	if steps != null:
		r["animation"] = steps[0]
		r["animation_fast"] = steps[1]
	if _anim_key() == "keep":
		# a hand-written sequence the form has no fields for stays as it was
		for key in ["animation", "animation_fast"]:
			if _keep_anim.has(key):
				r[key] = _keep_anim[key]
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
		# the card of the level being shown (the whole row carries "levels", which the card does not need)
		var data = Dominoes.make_data(Dominoes.TY.size(), DominoSchema.to_row(read_form()))
		var d = load("res://scripts/domino.gd").new(data)
		var info = load("res://scenes/domino_info.tscn").instantiate()
		info.links_open_popup = false
		card_holder.add_child(info)        # (in the tree first: the card finds its labels when it is ready)
		info.show_domino(_game, d)
		problems_l.text = "[color=#80e080]Looks fine.[/color]"
	else:
		problems_l.text = "[color=#ff8080]" + "\n".join(PackedStringArray(errs)) + "[/color]"
	_fill_text()
	copy_b.disabled = not errs.is_empty()
	save_b.disabled = not errs.is_empty() or not OS.has_feature("editor")
	return errs


func _on_copy() -> void:
	var row := read_row()
	DisplayServer.clipboard_set(DominoSchema.row_text(row))
	if _editing != "":
		_say("Copied. In dominoes.gd, replace the whole entry named \"%s\" with it." % _editing)
	else:
		_say("Copied. Paste it into CATALOGUE in dominoes.gd, above the line \"NEW DOMINOES GO ABOVE THIS LINE\".")


func _on_save() -> void:
	var errs := _refresh()
	if not errs.is_empty():
		return
	var row := read_row()
	var problem := DominoSchema.save_to_file(row, _editing)
	if problem != "":
		_say(problem)
		return
	_say("Saved \"%s\" into scripts/dominoes.gd. Restart the game to play with it." % row.name)
	if _editing == "":
		# it is in the file now: the next Save replaces that entry instead of adding it a second time
		_editing = str(row.name)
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
	o.item_selected.connect(_on_any)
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


## An OptionButton that does not refresh the form (for the random domino window).
func _plain_option(items: Array, selected: String) -> OptionButton:
	var o := OptionButton.new()
	for i in items.size():
		o.add_item(str(items[i]))
		if str(items[i]) == selected:
			o.select(i)
	return o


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


## Is there an attack effect in this readable row? (An attack with the contact box off is written as "non-contact".)
static func _row_attacks(r: Dictionary) -> bool:
	for fx in DominoSchema.to_row(r).get("fx", []):
		if EffectFactory.make(fx).is_attack():
			return true
	return false
