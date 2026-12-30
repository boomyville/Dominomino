extends CanvasLayer
## "Create a domino" / "Edit a domino": a window for making or changing a domino without writing the table by hand. Drop-downs and fields on the left, the
## card as it will look on the right (with anything wrong in red). Save writes the entry into dominoes.json, at the end of the list
## after Garbage; that only works when the game runs from the Godot editor (a running game cannot write into res://).
## Copy puts the same text on the clipboard. A new domino is in the game the next time it starts.
## Edit mode (open(game, "Slash"), or the Edit button in the library): the form starts as that domino, the name is locked and Save
## replaces its entry in dominoes.json. What the form has no field for ("levels", a hand-written animation) is kept as it was.
## The Help button opens a long text on how to make a domino with several effects (domino_help.gd).
## "Edit as text" shows the whole entry (a list per level for what changes) written like dominoes.json, to type in and Apply; "Write out
## levels" adds the levels the game would work out to it, ready to change. "Random" rolls a new domino from a rarity,
## attack / skill and two pips (domino_random.gd), upgrades and downgrade included, for you to name and Save.
##
## It is a CanvasLayer in the root of the scene tree, like the domino modal (DominoCreator.of(tree)). The form reads and writes
## the readable row format of dominoes.json, see domino_schema.gd.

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
const DominoValue = preload("res://scripts/domino_value.gd")
const DominoSimilar = preload("res://scripts/domino_similar.gd")
const DominoBenchWindow = preload("res://scripts/domino_bench_window.gd")
const UNDO_STEPS := 50

const NO_NUMBER := "(no number)"
const DEFAULT_PIPS := "(both pips added)"
const AUTOMATIC := "Automatic (from the effects)"
const KEEP := "Keep what dominoes.json has"
const ANIMATIONS := {
	AUTOMATIC: null,
	"Melee attack": "melee",
	"Melee attack with a sprite effect": "melee_fx",
	"Cast (skill)": "cast",
	"Summon": "summon",
	"Template: Melee attack": {"template": "melee"},
	"Template: Melee attack + knockback": {"template": "melee_knockback"},
	"Template: Regular spell": {"template": "spell"},
	"Template: Regular spell on the target": {"template": "spell", "on": "target"},
	"Template: Regular spell + jump": {"template": "spell_jump"},
	"Template: Mega spell": {"template": "mega_spell"},
	KEEP: "keep",
}
## What the "Add effect" button adds.
const NEW_EFFECT := {"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0}
## The keys of an effect the form has a field for. Any other key goes into that effect's extras box.
const EFFECT_FIELDS := ["type", "scaling", "per_pip", "pips_per_point", "plus", "amount", "hits", "pips_used"]
const NO_EFFECT := "(none)"
const SLOTS := 4          # effect rows always on screen (a domino with more gets more)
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
var _effect_rows := []          # {"box", "type", "amount", "levels", "hits", "used", "extra", "adv", "adv_b", "was", "error"}
var more_b: Button              # shows / hides the rarely used options
var more_box: VBoxContainer
var level_names_l: Label        # which level each value of an "upgrades" list is for
var pop_holder: Control         # the small window that opens on a click on an effect of the card
var pop_title: Label
var pop_amount: LineEdit
var pop_levels: LineEdit
var pop_levels_row: Control
var pop_error: Label
var _pop_row = null
var undo_b: Button
var undo_pause_ms := 800        # changes closer together than this (typing) are one step
var _history := []              # {"row", "editing"} before each step, oldest first
var _now := {}                  # the domino as it is, to go into the history on the next change
var _changed_at := 0
var _new_step := false          # the next change is its own step, however quick
var _restoring := false
var cards_holder: Control       # the window with cards side by side (all levels, a similar domino)
var cards_title: Label
var cards_flow: HFlowContainer
var similar_l: RichTextLabel
var _similar := DominoSimilar.new()
var sim_b: Button
var try_b: Button
var sim_window = null        # domino_bench_window.gd
# "Edit as text": the whole entry (with "levels") written like dominoes.json, to read or change in one go.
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
	undo_b = _button("Undo", undo)
	undo_b.tooltip_text = "Take back the last change, a Random roll or a switch to another domino (Ctrl+Z)"
	undo_b.disabled = true
	head.add_child(undo_b)
	var dup_b := _button("Duplicate", duplicate_domino)
	dup_b.tooltip_text = "A new domino that starts as a copy of this one"
	head.add_child(dup_b)
	save_b = _button("Save", _on_save)
	save_b.tooltip_text = "Write the domino into data/dominoes.json (only when the game runs from the Godot editor)"
	head.add_child(save_b)
	copy_b = _button("Copy entry", _on_copy)
	head.add_child(copy_b)
	var rand_b := _button("Random", _open_random)
	rand_b.tooltip_text = "Make a random domino: you pick rarity, attack / skill and pips, the rest is rolled"
	head.add_child(rand_b)
	sim_b = _button("Sim", open_sim)
	sim_b.tooltip_text = "Let the computer play with this domino, and compare with earlier versions (it need not be saved)"
	head.add_child(sim_b)
	try_b = _button("Try it", try_it)
	try_b.tooltip_text = "Fight with this domino in your hand, in the battle sandbox (it need not be saved)"
	head.add_child(try_b)
	head.add_child(_button("Help", _open_help))
	head.add_child(_button("Close", close))
	for c in head.get_children():
		if c is Button:
			c.custom_minimum_size.x = 64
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
	side_scroll.custom_minimum_size = Vector2(270, 0)
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(side_scroll)
	ScrollPager.attach(side_scroll)
	preview_box = VBoxContainer.new()
	preview_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_box.add_theme_constant_override("separation", 8)
	side_scroll.add_child(preview_box)
	_build_preview()
	_build_form()
	_build_help()
	_build_random()
	_build_popup()
	_build_cards()
	sim_window = DominoBenchWindow.new()
	holder.add_child(sim_window)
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
	pop_holder.visible = false
	cards_holder.visible = false
	sim_window.visible = false
	_history.clear()
	_now = {}
	undo_b.disabled = true
	_similar.reset()
	_fill_load_list()
	visible = true            # (it is hidden while a domino is being tried)
	holder.visible = true
	start(edit_name)
	name_e.grab_focus()


## Open with a row that is not saved yet (Domino chatbot). replaces: the domino it changes ("" a new one).
func open_draft(game, row: Dictionary, replaces: String = "") -> void:
	open(game, replaces)
	_load_whole(DominoSchema.expand(row).duplicate(true))
	_refresh()


## Start a new domino ("") or the editing of one (its name).
func start(edit_name: String = "") -> void:
	_say("")
	_new_step = true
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


## The readable row of a domino in dominoes.json (a copy), {} if there is none of that name.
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
	sim_window.bench.stop()
	holder.visible = false


func _input(event: InputEvent) -> void:
	if not visible:
		return
	# Ctrl+Z, unless a text box has the keyboard (it undoes its own typing)
	if holder.visible and event.is_action_pressed("ui_undo"):
		var focus := get_viewport().gui_get_focus_owner()
		if not (focus is LineEdit or focus is TextEdit):
			undo()
			get_viewport().set_input_as_handled()
			return
	if holder.visible and event.is_action_pressed("ui_cancel"):
		if cards_holder.visible:
			cards_holder.visible = false
		elif pop_holder.visible:
			pop_holder.visible = false
		elif help_holder.visible:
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
	fields_box = VBoxContainer.new()
	fields_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fields_box.add_theme_constant_override("separation", 6)
	form.add_child(fields_box)
	name_e = LineEdit.new()
	name_e.placeholder_text = "Name, e.g. Flame Jab"
	name_e.text_changed.connect(_on_any)
	fields_box.add_child(_labelled("Name", name_e))
	similar_l = RichTextLabel.new()
	similar_l.bbcode_enabled = true
	similar_l.fit_content = true
	similar_l.scroll_active = false
	similar_l.meta_clicked.connect(func(meta): show_similar(str(meta)))
	fields_box.add_child(similar_l)
	similar_l.visible = false

	rarity_o = _option(DominoSchema.RARITY.keys(), "common")
	tier_o = _option(["common", "uncommon", "rare"], "common")
	rarity_o.item_selected.connect(func(_i):
		_fill_levels()
		_refresh())
	tier_o.item_selected.connect(func(_i):
		_fill_levels()
		_refresh())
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
	cond_x.allow_greater = true        # the arrows go 0 to 5, a bigger X can be typed (or written in dominoes.json)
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
	var eh := HBoxContainer.new()
	eh.add_theme_constant_override("separation", 6)
	for h in [["Effect", 176], ["Amount", 76], ["Upgrades: one value per level", 0]]:
		var hl := Label.new()
		hl.text = h[0]
		hl.custom_minimum_size.x = h[1]
		eh.add_child(hl)
	fields_box.add_child(HSeparator.new())
	fields_box.add_child(eh)
	effects_box = VBoxContainer.new()
	effects_box.add_theme_constant_override("separation", 4)
	fields_box.add_child(effects_box)
	level_names_l = _hint("")
	fields_box.add_child(level_names_l)
	fields_box.add_child(_hint("Amount: 7 = always 7, p = the pips, p+2, 2p, p/3 (rounded up), p//3 (down), ~1.5p (rounded). Click a number on the card to change it there."))
	var add_b := _button("Add a fifth effect", func():
		_add_effect({})
		_on_any())
	add_b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	fields_box.add_child(add_b)
	more_b = _button("More options  (flags, categories, text, animation)", func(): _show_more(not more_box.visible))
	more_b.set_meta("always_on", true)
	more_b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	fields_box.add_child(HSeparator.new())
	fields_box.add_child(more_b)
	more_box = VBoxContainer.new()
	more_box.visible = false
	more_box.add_theme_constant_override("separation", 6)
	fields_box.add_child(more_box)
	complexity_o = _plain_option(["automatic", "1", "2", "3", "4"], "automatic")
	complexity_o.item_selected.connect(_on_any)
	more_box.add_child(_labelled("Complexity", complexity_o))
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
	more_box.add_child(_labelled("Options", flags))
	more_box.add_child(_labelled("Categories", cat_grid))
	short_e = LineEdit.new()
	short_e.placeholder_text = "optional, e.g. {0}{damage}"
	short_e.text_changed.connect(_on_any)
	more_box.add_child(_labelled("Short text", short_e))
	long_e = LineEdit.new()
	long_e.placeholder_text = "optional, e.g. Deal {0} damage."
	long_e.text_changed.connect(_on_any)
	more_box.add_child(_labelled("Long text", long_e))

	anim_o = _option(ANIMATIONS.keys(), AUTOMATIC)
	anim_o.item_selected.connect(func(_i):
		fx_e.visible = _anim_key() == "melee_fx"
		_on_any())
	fx_e = LineEdit.new()
	fx_e.placeholder_text = "sprite effect name, e.g. Strike1 (scenes/fx)"
	fx_e.visible = false
	fx_e.text_changed.connect(_on_any)
	var ar := VBoxContainer.new()
	ar.add_child(anim_o)
	ar.add_child(fx_e)
	more_box.add_child(_labelled("Animation", ar))
	_build_text_panel()
	for i in SLOTS:
		_add_effect({} if i > 0 else NEW_EFFECT)


## One effect row: the type, its amount, the list per level, and (behind "...") the rarely used keys.
## preset is a readable effect row; {} is an empty slot, null a new damage effect.
func _add_effect(preset = null) -> void:
	if preset == null:
		preset = NEW_EFFECT
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 6)
	v.add_child(r1)
	var type_o := _plain_option([NO_EFFECT] + DominoSchema.EFFECT.keys(), str(preset.get("type", NO_EFFECT)))
	type_o.fit_to_longest_item = false
	type_o.clip_text = true
	type_o.custom_minimum_size = Vector2(176, 0)
	var amount := LineEdit.new()
	amount.custom_minimum_size = Vector2(76, 0)
	amount.text = DominoValue.format(preset)
	var levels := LineEdit.new()
	levels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var adv_b := Button.new()
	adv_b.text = "..."
	adv_b.tooltip_text = "More for this effect: which pips, hits, extra keys"
	adv_b.set_meta("always_on", true)
	for c in [type_o, amount, levels, adv_b]:
		r1.add_child(c)
	var adv := VBoxContainer.new()
	adv.add_theme_constant_override("separation", 2)
	v.add_child(adv)
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 6)
	adv.add_child(r2)
	var ul := Label.new()
	ul.text = "number comes from"
	var used_o := _option([DEFAULT_PIPS] + DominoSchema.PIPS_USED.keys(), str(preset.get("pips_used", DEFAULT_PIPS)))
	var hits_l := Label.new()
	hits_l.text = "hits"
	var hits_s := _spin(0, 99, 1, float(preset.get("hits", 0)))
	for c in [ul, used_o, hits_l, hits_s]:
		r2.add_child(c)
	var extra := LineEdit.new()
	extra.placeholder_text = "extras: key=value, key=value (domino=Throwing Knife, where=board...)"
	var rest := []
	for k in preset:
		if not EFFECT_FIELDS.has(k):
			rest.append("%s=%s" % [k, str(preset[k])])
	extra.text = ", ".join(PackedStringArray(rest))
	extra.text_changed.connect(_on_any)
	adv.add_child(extra)
	adv.visible = extra.text != "" or preset.has("pips_used") or preset.has("hits")
	var row := {"box": v, "type": type_o, "amount": amount, "levels": levels, "hits": hits_s, "used": used_o,
			"extra": extra, "adv": adv, "adv_b": adv_b, "was": str(preset.get("type", NO_EFFECT)), "error": ""}
	_effect_rows.append(row)
	effects_box.add_child(v)
	adv_b.pressed.connect(func(): adv.visible = not adv.visible)
	type_o.item_selected.connect(func(_i): _type_changed(row))
	amount.text_changed.connect(_on_any)
	levels.text_changed.connect(func(_t): _levels_typed(row))
	levels.focus_exited.connect(_on_any)
	_type_look(row)


func _type_of(row: Dictionary) -> String:
	return row.type.get_item_text(row.type.selected)


static func _numbered(type: String) -> bool:
	return type != NO_EFFECT and not DominoSchema.NO_NUMBER.has(type)


## Grey out what an empty slot (or an effect without a number) has no use for.
func _type_look(row: Dictionary) -> void:
	var type := _type_of(row)
	var on := type != NO_EFFECT and (_view == 1 or level_custom.button_pressed)
	row.amount.editable = on
	row.levels.editable = type != NO_EFFECT and _view == 1
	row.amount.placeholder_text = "" if type == NO_EFFECT else ("5 or p+1" if _numbered(type) else "optional")
	row.adv_b.disabled = type == NO_EFFECT
	if type == NO_EFFECT:
		row.adv.visible = false


func _type_changed(row: Dictionary) -> void:
	var type := _type_of(row)
	if not _numbered(type):
		row.amount.text = ""
	elif row.amount.text == "":
		row.amount.text = "p"
	row.levels.text = ""
	row.error = ""
	if _view == 1:
		_retype_levels(row, type)
	row.was = type
	_type_look(row)
	_on_any()


## The levels written by hand follow a change of an effect's type (or its removal) on the base domino.
func _retype_levels(row: Dictionary, type: String) -> void:
	if row.was == NO_EFFECT or row.was == type:
		return
	var nth := _nth(row, row.was)
	for lv in _levels:
		if not _levels[lv].has("effects"):
			continue
		var list: Array = _levels[lv]["effects"].duplicate(true)
		var j := _find(list, row.was, nth)
		if j < 0:
			continue
		if type == NO_EFFECT:
			list.remove_at(j)
		else:
			list[j]["type"] = type
			if not _numbered(type):
				list[j] = DominoValue.put(list[j], {})
		_levels[lv]["effects"] = list


## How many slots above this one hold an effect of this type: the third slot can be the second "damage".
func _nth(row: Dictionary, type: String) -> int:
	var n := 0
	for other in _effect_rows:
		if is_same(other, row):
			break
		if _type_of(other) == type:
			n += 1
	return n


## The index of the nth effect of this type in a readable list, or -1.
static func _find(list: Array, type: String, nth: int) -> int:
	for i in list.size():
		if list[i].get("type", "") == type:
			if nth == 0:
				return i
			nth -= 1
	return -1


func _show_more(on: bool) -> void:
	more_box.visible = on
	more_b.text = "Fewer options" if on else "More options  (flags, categories, text, animation)"


# ---------- one value per level ----------

func _sorted_levels() -> Array:
	var ids := _level_ids.duplicate()
	ids.sort()
	return ids


## The readable row of another level than the base: what was written by hand, or what the game works out.
func _level_row(lv: int) -> Dictionary:
	return _merge(_base, _levels[lv]) if _levels.has(lv) else _generated(lv)


## The values of one slot, level by level, as the list is typed.
func _column(row: Dictionary) -> Array:
	var type := _type_of(row)
	var nth := _nth(row, type)
	var out := []
	for lv in _sorted_levels():
		var list: Array = (_base if lv == 1 else _level_row(lv)).get("effects", [])
		var j := _find(list, type, nth)
		if j < 0:
			out.append(DominoValue.NONE)
		else:
			var t: String = DominoValue.format(list[j])
			out.append(t if t != "" else DominoValue.YES)
	return out


## What the game works out for a level, with only the effects the base domino has: a level written from the lists starts
## like this, so it does what the lists show (no bonus effect slips in that no list has).
func _auto_listed(lv: int) -> Dictionary:
	var out := _generated(lv).duplicate(true)
	var left: Array = _base.get("effects", []).map(func(e): return e.type)
	var list := []
	for e in out.get("effects", []):
		if left.has(e.type):
			left.erase(e.type)
			list.append(e)
	out["effects"] = list
	return out


## Keep a level's row. It is dropped (the game works it out again) when it says nothing of its own: a new one that is just
## what the game makes, or a written one whose list was cleared back to that.
func _keep_level(lv: int, level: Dictionary, cleared: bool) -> void:
	var patch := _diff(level, _base)
	if (cleared or not _levels.has(lv)) and (patch == _diff(_generated(lv), _base) or patch == _diff(_auto_listed(lv), _base)):
		_levels.erase(lv)
	else:
		_levels[lv] = patch


## Something was typed in a list per level: put it into the levels as soon as it is complete.
func _levels_typed(row: Dictionary) -> void:
	var type := _type_of(row)
	if _view != 1 or type == NO_EFFECT:
		return
	row.error = ""
	_base = read_form()
	var nth := _nth(row, type)
	var ids := _sorted_levels()
	var values := []
	if row.levels.text.strip_edges() != "":
		var got := DominoValue.parse_list(row.levels.text, ids.size(), _numbered(type))
		if got.has("error"):
			row.error = got.error
			_refresh()
			return
		values = got.values
		var at_base: String = values[ids.find(1)]
		if at_base == DominoValue.NONE:
			row.error = "the base domino (value %d) cannot be \"-\": set the effect to (none) instead" % (ids.find(1) + 1)
			_refresh()
			return
		row.amount.text = "" if at_base == DominoValue.YES else at_base
		_base = read_form()
	for i in ids.size():
		var lv: int = ids[i]
		if lv == 1:
			continue
		# cleared: back to what the game works out (only levels written by hand differ from it)
		if values.is_empty() and not _levels.has(lv):
			continue
		var level: Dictionary = _level_row(lv).duplicate(true) if _levels.has(lv) else _auto_listed(lv)
		var list: Array = level.get("effects", []).duplicate(true)
		var j := _find(list, type, nth)
		var token: String = values[i] if not values.is_empty() else ""
		if values.is_empty():
			var auto: Array = _generated(lv).get("effects", [])
			var k := _find(auto, type, nth)
			if k < 0:
				token = DominoValue.NONE
			else:
				token = DominoValue.format(auto[k])
		if token == DominoValue.NONE:
			if j >= 0:
				list.remove_at(j)
		else:
			var own: Array = _base.effects
			var e: Dictionary = list[j] if j >= 0 else own[_find(own, type, nth)].duplicate(true)
			e = DominoValue.put(e, DominoValue.parse(token))
			if j >= 0:
				list[j] = e
			else:
				list.insert(mini(_effect_rows.find(row), list.size()), e)
		level["effects"] = list
		if not _levels.has(lv) and level.effects == _auto_listed(lv).effects:
			continue
		_keep_level(lv, level, values.is_empty())
	_refresh()


## Show the lists per level: greyed (as a hint) while the game works every level out, as text once some are written.
func _fill_columns() -> void:
	var ids := _sorted_levels()
	var names := []
	for lv in ids:
		names.append("downgrade" if lv == 0 else ("base" if lv == 1 else "+".repeat(lv - 1)))
	level_names_l.text = "Upgrades order: %s  (%d commas). \"-\" = not on that level. Empty = the game decides (typed lists drop any bonus effect the game would add)." % [", ".join(PackedStringArray(names)), ids.size() - 1]
	for row in _effect_rows:
		var list := ""
		if _type_of(row) != NO_EFFECT:
			list = ", ".join(PackedStringArray(_column(row)))
		row.levels.placeholder_text = list
		if row.error == "" and not row.levels.has_focus():
			row.levels.text = list if not _levels.is_empty() else ""


# ---------- the small window on a click on the card ----------

func _build_popup() -> void:
	pop_holder = Control.new()
	pop_holder.visible = false
	pop_holder.mouse_filter = Control.MOUSE_FILTER_STOP
	pop_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(pop_holder)
	var tint := ColorRect.new()
	tint.color = Color(0.0, 0.0, 0.0, 0.35)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			pop_holder.visible = false)
	pop_holder.add_child(tint)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pop_holder.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)
	pop_title = Label.new()
	pop_title.theme_type_variation = &"HeadingText"
	box.add_child(pop_title)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	var minus := _button("-1", _popup_step.bind(-1))
	minus.custom_minimum_size.x = 44
	pop_amount = LineEdit.new()
	pop_amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_amount.text_changed.connect(func(t: String):
		_pop_row.amount.text = t
		_refresh()
		_popup_fill())
	pop_amount.text_submitted.connect(func(_t): pop_holder.visible = false)
	var plus := _button("+1", _popup_step.bind(1))
	plus.custom_minimum_size.x = 44
	for c in [minus, pop_amount, plus]:
		r.add_child(c)
	box.add_child(r)
	pop_levels = LineEdit.new()
	pop_levels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_levels.text_changed.connect(func(t: String):
		_pop_row.levels.text = t
		_levels_typed(_pop_row)
		_popup_fill())
	pop_levels_row = _labelled("Upgrades", pop_levels)
	box.add_child(pop_levels_row)
	pop_error = _hint("")
	box.add_child(pop_error)
	var done := _button("Done", func(): pop_holder.visible = false)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(done)


## A click on the number or line of an effect of the card ("fx:1" is the second effect).
func _card_clicked(meta) -> void:
	var at := str(meta).trim_prefix("fx:")
	if not str(meta).begins_with("fx:") or not at.is_valid_int():
		return
	var used: Array = _effect_rows.filter(func(row): return _type_of(row) != NO_EFFECT)
	if at.to_int() >= used.size():
		return
	if _view != 1 and not level_custom.button_pressed:
		_say("Tick \"Write this level by hand\" to change this level, or edit its value in the Upgrades list of the base domino.")
		return
	_pop_row = used[at.to_int()]
	pop_title.text = "Effect %d: %s" % [at.to_int() + 1, _type_of(_pop_row)]
	_popup_fill()
	pop_holder.visible = true
	pop_amount.grab_focus()
	pop_amount.select_all()


func _popup_fill() -> void:
	if pop_amount.text != _pop_row.amount.text:
		pop_amount.text = _pop_row.amount.text
	pop_levels_row.visible = _view == 1
	pop_levels.placeholder_text = _pop_row.levels.placeholder_text
	if not pop_levels.has_focus():
		pop_levels.text = _pop_row.levels.text
	var problem: String = _pop_row.error
	if DominoValue.parse(_pop_row.amount.text) == null:
		problem = "Not understood. Try 5, p, p+2, 2p or p/3."
	pop_error.text = problem


func _popup_step(by: int) -> void:
	_pop_row.amount.text = DominoValue.step(_pop_row.amount.text, by)
	_refresh()
	_popup_fill()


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
	for i in SLOTS:
		_add_effect({} if i > 0 else NEW_EFFECT)
	_show_more(false)
	_select(anim_o, AUTOMATIC)
	anim_o.set_item_disabled(anim_o.item_count - 1, true)       # "keep" only makes sense for a domino that has an animation
	_keep_anim = {}
	fx_e.text = ""
	fx_e.visible = false


## Fill the form from a readable row (a domino of dominoes.json).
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
	var list: Array = r.get("effects", [])
	for i in maxi(SLOTS, list.size()):
		_add_effect(list[i] if i < list.size() else {})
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
	for row in _effect_rows:
		_type_look(row)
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
	for row in _effect_rows:
		_type_look(row)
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
		if c.has_meta("always_on"):
			continue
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
	text_b.tooltip_text = "The whole entry, levels included, written like dominoes.json"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(text_b)
	var hint := Label.new()
	hint.text = "Read or type the whole entry, upgrades included"
	hint.modulate.a = 0.75
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hint)
	more_box.add_child(row)
	text_holder = VBoxContainer.new()
	text_holder.visible = false
	text_holder.add_theme_constant_override("separation", 4)
	more_box.add_child(text_holder)
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "Written like an entry in dominoes.json. A value that changes with the level is a list with one entry per level, starting at level 0: \"amount\": [5, 7, 10]. null leaves it out on that level, and \"type\": [null, \"end_turn\", null] gives only level 1 that effect. When the ORDER of effects changes, \"effects\" holds a whole list for each level instead. Every level is written; one you did not write by hand gets what the game works out. Apply puts the text into the form."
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
	if on:
		_show_more(true)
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
	_say("Random %s %s made. Change the name (and anything else), then Save to add it to dominoes.json. Random again to roll another." % [rarity, type])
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
		if _type_of(row) != NO_EFFECT:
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
		if steps[1] != null:
			r["animation_fast"] = steps[1]
	if _anim_key() == "keep":
		# a hand-written sequence the form has no fields for stays as it was
		for key in ["animation", "animation_fast"]:
			if _keep_anim.has(key):
				r[key] = _keep_anim[key]
	return r


func _read_effect(row: Dictionary) -> Dictionary:
	var e := {"type": _type_of(row)}
	var parsed = DominoValue.parse(row.amount.text)      # (null: not understood, _refresh() reports it)
	if parsed != null:
		e.merge(parsed)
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
	var key = _anim_key()
	if key is Dictionary:
		return [key.duplicate(true), null]
	match key:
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


# ---------- undo, duplicate ----------

## Called with the domino after every change. A half-typed amount or list is not a state to go back to.
func _record(row: Dictionary) -> void:
	if _restoring:
		return
	for slot in _effect_rows:
		if slot.error != "" or (_type_of(slot) != NO_EFFECT and DominoValue.parse(slot.amount.text) == null):
			return
	var cur := {"row": row.duplicate(true), "editing": _editing}
	if cur == _now:
		return
	var at := Time.get_ticks_msec()
	if not _now.is_empty() and (_new_step or at - _changed_at >= undo_pause_ms):
		_history.append(_now)
		if _history.size() > UNDO_STEPS:
			_history.pop_front()
	_now = cur
	_changed_at = at
	_new_step = false
	undo_b.disabled = _history.is_empty()


func undo() -> void:
	if _history.is_empty():
		return
	var was: Dictionary = _history.pop_back()
	_restoring = true
	pop_holder.visible = false
	_set_editing(was.editing)
	_load_whole(was.row.duplicate(true))
	_restoring = false
	_now = {"row": read_row().duplicate(true), "editing": _editing}
	_new_step = true
	undo_b.disabled = _history.is_empty()
	_say("Undone.")


## Which entry of dominoes.json the form is editing ("" a new one).
func _set_editing(name_: String) -> void:
	_editing = name_
	title_l.text = "Edit a domino: " + name_ if name_ != "" else "Create a domino"
	load_o.select(0)
	for i in load_o.item_count:
		if name_ != "" and load_o.get_item_text(i) == name_:
			load_o.select(i)


func duplicate_domino() -> void:
	var row := read_row().duplicate(true)
	var stem: String = str(row.name) if str(row.name) != "" else "New domino"
	var name_ := stem + " Copy"
	var n := 2
	while Dominoes.index_of(name_) >= 0:
		name_ = "%s Copy %d" % [stem, n]
		n += 1
	row["name"] = name_
	_new_step = true
	_set_editing("")
	_load_whole(row)
	_say("This is a new domino, \"%s\". Give it a name, change it, then Save." % name_)
	name_e.grab_focus()
	name_e.select_all()


# ---------- cards side by side: all levels, a similar domino ----------

func _build_cards() -> void:
	cards_holder = Control.new()
	cards_holder.visible = false
	cards_holder.mouse_filter = Control.MOUSE_FILTER_STOP
	cards_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(cards_holder)
	var tint := ColorRect.new()
	tint.color = Color(0.0, 0.0, 0.0, 0.6)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cards_holder.add_child(tint)
	var frame := MarginContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 20)
	cards_holder.add_child(frame)
	var panel := PanelContainer.new()
	frame.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	cards_title = Label.new()
	cards_title.theme_type_variation = &"HeadingText"
	cards_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(cards_title)
	head.add_child(_button("Back", func(): cards_holder.visible = false))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	ScrollPager.attach(scroll)
	cards_flow = HFlowContainer.new()
	cards_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	cards_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_flow.add_theme_constant_override("h_separation", 10)
	cards_flow.add_theme_constant_override("v_separation", 10)
	scroll.add_child(cards_flow)


static func _level_name(lv: int) -> String:
	return "Downgrade" if lv == 0 else ("Base" if lv == 1 else "Level " + "+".repeat(lv - 1))


## entries: {"level", "row"}. pick: a button over each card that goes to that level in the form.
func _show_cards(title: String, entries: Array, pick: bool) -> void:
	cards_title.text = title
	for c in cards_flow.get_children():
		cards_flow.remove_child(c)
		c.queue_free()
	for entry in entries:
		var col := VBoxContainer.new()
		cards_flow.add_child(col)
		var lv: int = entry.level
		if pick:
			col.add_child(_button(_level_name(lv), func():
				cards_holder.visible = false
				_switch_level(lv)))
		else:
			var l := Label.new()
			l.text = _level_name(lv)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(l)
		var row: Dictionary = entry.row.duplicate(true)
		if str(row.get("name", "")) == "":
			row["name"] = "New domino"
		if not DominoSchema.validate(row).is_empty():
			col.add_child(_hint("This level has a problem."))
			continue
		var info = _card_of()
		col.add_child(info)
		info.show_domino(_game, _domino_of(row))
		info.cards.visible = false      # the status cards would not fit side by side
	cards_holder.visible = true


func show_all_levels() -> void:
	_commit_view()
	var entries := []
	for lv in _sorted_levels():
		entries.append({"level": lv, "row": _base if lv == 1 else _level_row(lv)})
	_show_cards("All levels (click a level to work on it)", entries, true)


func show_similar(name_: String) -> void:
	var row := catalogue_row(name_)
	if row.is_empty():
		return
	var base := row.duplicate(true)
	base.erase("levels")
	var entries := [{"level": 1, "row": base}]
	for k in row.get("levels", {}):
		entries.append({"level": int(k), "row": _merge(base, row.levels[k])})
	entries.sort_custom(func(a, b): return a.level < b.level)
	_show_cards(name_ + " (already in the game)", entries, false)


func _fill_similar(row: Dictionary) -> void:
	var lines := PackedStringArray()
	for hit in _similar.find(row, _editing):
		lines.append("[url=%s]%s[/url]  %d%%%s" % [hit.name, hit.name, roundi(hit.score * 100),
				"  [color=#ffd060]near copy[/color]" if hit.score >= DominoSimilar.NEAR_COPY else ""])
	similar_l.text = "Similar: " + ",  ".join(lines) if not lines.is_empty() else ""
	similar_l.visible = not lines.is_empty()


## The window that tests the domino of the form, at the level shown.
func open_sim() -> void:
	var errs := _refresh()
	if not errs.is_empty() and not (errs.size() == 1 and "already exists" in str(errs[0])):
		_say("Fix the problems shown under the card first.")
		return
	_commit_view()
	sim_window.show_for(read_row(), _view)


## Play with the domino on screen: the battle sandbox, then back here with your changes as they were.
func try_it() -> void:
	var errs := _refresh()
	if not errs.is_empty() and not (errs.size() == 1 and "already exists" in str(errs[0])):
		_say("Fix the problems shown under the card first.")
		return
	_commit_view()
	var main = get_tree().current_scene
	if main == null or not main.has_method("try_domino"):
		return
	main.try_domino(read_row(), _view, self)


# ---------- preview, copy, save ----------

func _build_preview() -> void:
	var l := Label.new()
	l.text = "Preview"
	l.theme_type_variation = &"HeadingText"
	preview_box.add_child(l)
	level_o = OptionButton.new()
	level_o.item_selected.connect(func(i: int): _switch_level(_level_ids[i]))
	level_custom = CheckBox.new()
	level_custom.text = "Write this level by hand"
	level_custom.toggled.connect(_on_custom_toggled)
	var lv_row := VBoxContainer.new()
	lv_row.add_child(level_o)
	lv_row.add_child(level_custom)
	level_custom.visible = false
	preview_box.add_child(lv_row)
	var all_b := _button("All levels side by side", show_all_levels)
	preview_box.add_child(all_b)
	level_note = Label.new()
	level_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	level_note.visible = false
	preview_box.add_child(level_note)
	card_holder = VBoxContainer.new()
	preview_box.add_child(card_holder)
	problems_l = RichTextLabel.new()
	problems_l.bbcode_enabled = true
	problems_l.fit_content = true
	problems_l.scroll_active = false
	preview_box.add_child(problems_l)


func _on_any(_x = null) -> void:
	_refresh()


## The problems of the form's row, with the preview card for it. The card is shown even while the name is missing or
## taken; with any other problem the last good card stays, faded.
func _refresh() -> Array:
	if _game == null:
		return []
	if _view == 1:
		_base = read_form()
	var row := read_row()
	var errs := DominoSchema.validate(row)
	for i in _effect_rows.size():
		var slot: Dictionary = _effect_rows[i]
		if _type_of(slot) == NO_EFFECT:
			continue
		if DominoValue.parse(slot.amount.text) == null:
			errs.append("effect slot %d: amount \"%s\" is not understood (try 5, p+2, p/3)" % [i + 1, slot.amount.text])
		if slot.error != "":
			errs.append("effect slot %d, upgrades: %s" % [i + 1, slot.error])
	if _editing == "" and Dominoes.index_of(str(row.name)) >= 0:
		errs.append("a domino called \"%s\" already exists" % row.name)
	_fill_columns()
	# the card of the level being shown (the whole row carries "levels", which the card does not need)
	var shown := read_form()
	if str(shown.name) == "":
		shown["name"] = "New domino"
	if DominoSchema.validate(shown).is_empty():
		_show_card(shown)
		card_holder.modulate.a = 1.0
	else:
		card_holder.modulate.a = 0.4
	if errs.is_empty():
		problems_l.text = "[color=#80e080]Looks fine.[/color]"
	else:
		problems_l.text = "[color=#ff8080]" + "\n".join(PackedStringArray(errs)) + "[/color]"
	_fill_text()
	_fill_similar(row)
	_record(row)
	copy_b.disabled = not errs.is_empty()
	save_b.disabled = not errs.is_empty() or not OS.has_feature("editor")
	return errs


func _show_card(shown: Dictionary) -> void:
	for c in card_holder.get_children():
		card_holder.remove_child(c)
		c.queue_free()
	var info = _card_of()
	info.link_effects = true
	card_holder.add_child(info)        # (in the tree first: the card finds its labels when it is ready)
	info.show_domino(_game, _domino_of(shown))
	info.text.meta_clicked.connect(_card_clicked)


func _domino_of(row: Dictionary):
	var data = Dominoes.make_data(Dominoes.TY.size(), DominoSchema.to_row(row))
	return load("res://scripts/domino.gd").new(data)


func _card_of():
	var info = load("res://scenes/domino_info.tscn").instantiate()
	info.links_open_popup = false
	return info


func _on_copy() -> void:
	var row := read_row()
	DisplayServer.clipboard_set(DominoSchema.row_text(row))
	if _editing != "":
		_say("Copied. In data/dominoes.json, replace the whole entry named \"%s\" with it." % _editing)
	else:
		_say("Copied. Paste it at the end of the list in data/dominoes.json.")


func _on_save() -> void:
	var errs := _refresh()
	if not errs.is_empty():
		return
	var row := read_row()
	var problem := DominoSchema.save_to_file(row, _editing)
	if problem != "":
		_say(problem)
		return
	_say("Saved \"%s\" into data/dominoes.json. Restart the game to play with it." % row.name)
	if _editing == "":
		# it is in the file now: the next Save replaces that entry instead of adding it a second time
		_editing = str(row.name)
		title_l.text = "Edit a domino: " + _editing
		name_e.editable = false


# ---------- small builders ----------

func _hint(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate.a = 0.75
	return l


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
