extends Control
## Artifact creator (dev tool). Title screen > Developer > Artifact creator. Edits data/relics.json, artifacts and
## weapons: nothing is kept until Save, and saving only works when the game is run from the Godot editor. It can only
## combine what relic.gd already knows how to do (relic_schema.gd lists it).

const Relics = preload("res://scripts/relics/relics.gd")
const RelicSchema = preload("res://scripts/relics/relic_schema.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const DominoText = preload("res://scripts/domino_text.gd")
const Icons = preload("res://scripts/icons.gd")
const Characters = preload("res://scripts/characters.gd")
const Enemies = preload("res://scripts/enemies.gd")
const StatusEffect = preload("res://scripts/effects/effect_status.gd")
const CondCount = preload("res://scripts/conditions/cond_count.gd")
const CondStatus = preload("res://scripts/conditions/cond_status.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")
const ScrollPager = preload("res://scripts/scroll_pager.gd")

const HOOK_NAMES := {"battle": "A battle starts", "turn": "Your turn starts", "turn_end": "Your turn ends",
		"play": "You play a domino", "victory": "You win a battle", "death": "You would die", "passive": "Always (passive)"}
const CONDITION_NAMES := {"": "(none)", "n": "A number: ...", "s": "A status: ...", "pip": "The domino has this pip",
		"double": "The domino is a double", "spentAll": "You used up all energy", "fullShield": "Shield is full",
		"excessShield": "Shield is above max", "energy4": "4 or more energy", "noAtkLast": "No attacks last turn",
		"emptyLast": "Ended last turn with empty hand", "lowLives": "You have lost a life", "every3": "Every 3rd battle",
		"oneLife": "You have 1 life"}
const ACTION_NAMES := {"energy": "Gain energy", "shield": "Gain shield", "max_shield": "Gain max shield",
		"draw": "Draw dominoes", "heal": "Heal HP", "damage": "Damage the enemy", "restack": "Restack discarded dominoes",
		"max_hp": "Gain max HP", "life": "Gain lives", "revive": "Gain lives and half HP",
		"free_wild": "? dominoes need not connect", "ignore_hand": "Ignore hold-N conditions", "max_energy": "Max energy",
		"rewards": "Extra reward choices", "gems": "Extra gems", "shop_discount": "Cheaper shop", "boon_up": "Stronger boons",
		"bargain": "Stronger boons and bad things", "rewind": "Rewind turn button"}
const WEAPON_TYPES := ["sword", "spear", "axe", "bow"]
const NEW_ARTIFACT := {"name": "New Artifact", "rarity": "common", "when": "battle", "action": "shield", "amount": 3,
		"text": "Start every battle with 3 :shield:."}
const NEW_WEAPON := {"name": "New Weapon", "rarity": "common", "weapon_type": "sword",
		"adds": [{"domino": "Strike", "copies": 2, "when": "battle", "where": "stack"}],
		"text": "Adds 2 Strike to your stack at the start of every battle."}

var path := RelicSchema.PATH
var file := {"artifacts": [], "weapons": []}      # the working copy
var kind := "artifacts"
var current := -1                # index into file[kind]
var saved_ids := {}              # ids the file had when read: other data may name them
var dirty := false
var _closing := false
var kind_buttons := {}
var find_e := LineEdit.new()
var names := VBoxContainer.new()
var form := VBoxContainer.new()
var preview := RichTextLabel.new()
var picture_l := Label.new()
var warn_l := Label.new()
var status := Label.new()
var save_b: Button


static func open_over(tree: SceneTree) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 121
	var creator: Control = load("res://scripts/relic_creator.gd").new()
	layer.add_child(creator)
	tree.root.add_child(layer)
	return creator


## Esc or Close. With unsaved changes it has to be pressed twice.
func close() -> void:
	if dirty and not _closing:
		_closing = true
		status.text = "Not saved. Close again to throw the changes away."
		return
	get_parent().queue_free()


func _input(event: InputEvent) -> void:
	if get_parent() is CanvasLayer and not get_parent().visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _ready() -> void:
	theme = UiThemes.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiThemes.pal().clear
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var columns := HBoxContainer.new()
	columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	columns.add_theme_constant_override("separation", 12)
	add_child(columns)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 200
	columns.add_child(left)
	var tabs := HBoxContainer.new()
	left.add_child(tabs)
	for k in ["artifacts", "weapons"]:
		var b := _button(tabs, k.capitalize(), show_kind.bind(k))
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kind_buttons[k] = b
	find_e.placeholder_text = "Search"
	find_e.text_changed.connect(func(_t): _build_names())
	left.add_child(find_e)
	_scrolled(left, names)
	_button(left, "New", add_new)
	_button(left, "Copy", copy_current)
	_button(left, "Delete", delete_current)

	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(middle)
	_scrolled(middle, form)

	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 270
	columns.add_child(right)
	var card := PanelContainer.new()
	preview.bbcode_enabled = true
	preview.custom_minimum_size = Vector2(250, 170)
	preview.meta_underlined = false
	card.add_child(preview)
	right.add_child(card)
	picture_l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	picture_l.add_theme_font_size_override("font_size", 11)
	right.add_child(picture_l)
	var warnings := VBoxContainer.new()
	warn_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warnings.add_child(warn_l)
	_scrolled(right, warnings)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(status)
	_button(right, "Try it", try_it)
	save_b = _button(right, "Save", save)
	_button(right, "Close", close)
	if path.begins_with("res://") and not OS.has_feature("editor"):
		save_b.disabled = true
		status.text = "Saving works only when the game is run from the Godot editor."
	load_from(path)


func load_from(from: String) -> void:
	path = from
	file = RelicSchema.load_file(path)
	saved_ids = {}
	for list in ["artifacts", "weapons"]:
		for r in file[list]:
			saved_ids[Icons.slug(r.name)] = true
	dirty = false
	show_kind(kind)


func show_kind(k: String) -> void:
	kind = k
	for key in kind_buttons:
		kind_buttons[key].set_pressed_no_signal(key == k)
	select(0 if not file[kind].is_empty() else -1)


func select(i: int) -> void:
	current = i
	_build_names()
	_build_form()


func row() -> Dictionary:
	return file[kind][current] if current >= 0 else {}


## Add at the end of the list (the order is what the same seed rolls from).
func add_new(from: Dictionary = {}) -> void:
	var r: Dictionary = (from if not from.is_empty() else (NEW_WEAPON if kind == "weapons" else NEW_ARTIFACT)).duplicate(true)
	r.name = _free_name(str(r.name))
	file[kind].append(r)
	find_e.text = ""
	_changed()
	select(file[kind].size() - 1)


func copy_current() -> void:
	if current < 0:
		return
	var r: Dictionary = row().duplicate(true)
	r.name = "%s copy" % r.name
	r.erase("starter")
	add_new(r)


func delete_current() -> void:
	if current < 0:
		return
	var users := used_by(Icons.slug(row().name))
	if not users.is_empty():
		status.text = "Not deleted: %s uses it (%s)." % [", ".join(users), row().name]
		return
	file[kind].remove_at(current)
	_changed()
	status.text = "Deleted (not saved yet). A saved run that has it may not load."
	select(mini(current, file[kind].size() - 1))


## Who names this id, so that it must not be renamed or removed.
func used_by(id: String) -> Array:
	var out := []
	for c in Characters.LIST:
		if Characters.hero(c).weapon == id:
			out.append(str(Characters.hero(c).title))
	if id == "piece_of_time":
		out.append("every new run")
	for e in Enemies.LIST:
		if Enemies.LIST[e].get("relics", []).has(id):
			out.append(str(Enemies.LIST[e].name))
	if FileAccess.get_file_as_string("res://data/events.json").contains("\"%s\"" % id):
		out.append("an event")
	return out


func _free_name(wanted: String) -> String:
	var taken := {}
	for list in ["artifacts", "weapons"]:
		for r in file[list]:
			taken[Icons.slug(r.name)] = true
	var out := wanted
	var n := 2
	while taken.has(Icons.slug(out)):
		out = "%s %d" % [wanted, n]
		n += 1
	return out


## Everything wrong in the whole file (a file with any of this is not saved).
func problems() -> Array:
	var out := []
	var ids := {}
	for list in ["artifacts", "weapons"]:
		for r in file[list]:
			for p in RelicSchema.errors(r, list == "weapons"):
				out.append("%s: %s" % [r.get("name", "?"), p])
			var id := Icons.slug(str(r.get("name", "")))
			if ids.has(id):
				out.append("two are called %s" % r.name)
			ids[id] = true
	for id in saved_ids:
		if not ids.has(id) and not used_by(id).is_empty():
			out.append("%s is used by %s: it cannot be renamed or removed" % [id, ", ".join(used_by(id))])
	return out


## Write the file. Battles and rewards after this use it.
func save() -> void:
	var wrong := problems()
	if not wrong.is_empty():
		status.text = "Not saved. %s" % wrong[0]
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		status.text = "Could not save (error %d)." % FileAccess.get_open_error()
		return
	f.store_string(RelicSchema.to_text(file))
	f.close()
	if path == RelicSchema.PATH:
		Relics.reload()
	load_saved_ids()
	dirty = false
	status.text = "Saved."


func load_saved_ids() -> void:
	saved_ids = {}
	for list in ["artifacts", "weapons"]:
		for r in file[list]:
			saved_ids[Icons.slug(r.name)] = true


## Fight with the artifact or weapon on screen (it need not be saved), then come back here.
func try_it() -> void:
	if current < 0:
		return
	if not RelicSchema.errors(row(), kind == "weapons").is_empty():
		status.text = "Fix the errors first."
		return
	var main = get_tree().current_scene
	if main == null or not main.has_method("try_relic"):
		return
	var hook := str(row().get("when", ""))
	if hook in ["victory", "death"] or (hook == "passive" and str(row().action) in ["rewards", "gems", "shop_discount", "boon_up", "bargain"]):
		status.text = "Note: a sandbox fight cannot show what it does (%s)." % HOOK_NAMES[hook].to_lower()
	main.try_relic(row().duplicate(true), kind == "weapons", self)


func _changed() -> void:
	dirty = true
	_closing = false
	status.text = "Not saved yet."


## Put a value in the row; a value that means "nothing" takes the key out.
func _set_value(key: String, v, empty = null) -> void:
	if empty != null and v == empty:
		row().erase(key)
	else:
		row()[key] = v
	_changed()
	_show_preview()
	if key == "name":
		_build_names()


## Same, and the form changes with it.
func _set_and_rebuild(key: String, v, empty = null) -> void:
	_set_value(key, v, empty)
	_build_form.call_deferred()


func _build_names() -> void:
	for c in names.get_children():
		names.remove_child(c)
		c.queue_free()
	var wanted := find_e.text.strip_edges()
	for i in file[kind].size():
		var label := str(file[kind][i].get("name", "?"))
		if wanted != "" and not label.containsn(wanted):
			continue
		var b := _button(names, "> " + label if i == current else label, select.bind(i))
		b.clip_text = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_pressed = i == current


func _build_form() -> void:
	for c in form.get_children():
		form.remove_child(c)
		c.queue_free()
	_show_preview()
	if current < 0:
		return
	var r := row()
	var name_e := LineEdit.new()
	name_e.text = str(r.name)
	name_e.text_changed.connect(func(t): _set_value("name", t))
	_row("Name", name_e)
	_row("Rarity", _choice({"common": "Common", "uncommon": "Uncommon", "rare": "Rare"}, r.rarity,
			func(v): _set_value("rarity", v)))
	if kind == "weapons":
		var types := {}
		for t in WEAPON_TYPES:
			types[t] = t.capitalize()
		_row("Weapon type", _choice(types, r.get("weapon_type", "sword"), func(v): _set_value("weapon_type", v)))
		_build_adds(r)
	else:
		_build_effect(r)
	_heading("Who finds it (none ticked: everyone)")
	var flow := HFlowContainer.new()
	var categories: Array = r.get("categories", [])
	for c in DominoSchema.CLASS_CATEGORIES + ["sword", "spear", "axe", "bow", "magic"]:
		_tick(flow, c, categories.has(c), func(on):
			var now: Array = row().get("categories", []).duplicate()
			now.erase(c)
			if on:
				now.append(c)
			_set_value("categories", now, []))
	form.add_child(flow)
	_tick(form, "A run starts with it (never offered or sold)", r.get("starter", false), func(on): _set_value("starter", on, false))
	_tick(form, "Only an event gives it", r.get("event_only", false), func(on): _set_value("event_only", on, false))
	_heading("Text (:energy: :shield: :fury: :power: :impair: :heal: :draw: show icons)")
	var text_e := TextEdit.new()
	text_e.text = str(r.get("text", ""))
	text_e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text_e.custom_minimum_size.y = 70
	text_e.text_changed.connect(func(): _set_value("text", text_e.text.replace("\n", " ")))
	form.add_child(text_e)


func _build_effect(r: Dictionary) -> void:
	var hook := str(r.get("when", "battle"))
	_row("When", _choice(HOOK_NAMES, hook, func(v):
		var passive: bool = v == "passive"
		if passive != RelicSchema.PASSIVES.has(row().get("action", "")):
			row().action = "max_hp" if passive else "shield"
		_set_and_rebuild("when", v)))
	_build_condition(r)
	_row("Do", _choice(_actions(hook), r.get("action", ""), func(v): _set_value("action", v)))
	_row("Amount", _spin(r.get("amount", 0), 0, 999, func(v): _set_value("amount", v)))
	if hook != "passive":
		var also := _actions(hook)
		also[""] = "(nothing)"
		_row("And also", _choice(also, r.get("also", {}).get("action", ""), func(v):
			if v == "":
				row().erase("also")
				_set_and_rebuild("action", row().action)
			else:
				_set_and_rebuild("also", {"action": v, "amount": row().get("also", {}).get("amount", 1)})))
		if r.has("also"):
			_row("Its amount", _spin(r.also.amount, 0, 999, func(v):
				row().also.amount = v
				_set_value("also", row().also)))
		_build_counter(r)
		_tick(form, "Only once per turn", r.get("once_per_turn", false), func(on): _set_value("once_per_turn", on, false))
		_tick(form, "Breaks after it works once", r.get("breaks", false), func(on): _set_value("breaks", on, false))
		_row("Order (higher first)", _spin(r.get("priority", 0), -99, 99, func(v): _set_value("priority", v, 0)))


func _actions(hook: String) -> Dictionary:
	var out := {}
	if hook == "passive":
		for a in RelicSchema.PASSIVES:
			out[a] = ACTION_NAMES.get(a, a)
		return out
	for a in RelicSchema.ACTIONS:
		out[a] = ACTION_NAMES.get(a, a)
	for kind_id in StatusEffect.KINDS:
		out[kind_id] = str(StatusEffect.KINDS[kind_id].text).replace("%d", "N")
	return out


## The condition: one of relic.gd's own, or a number / status condition as dominoes have.
func _build_condition(r: Dictionary) -> void:
	var id := str(r.get("condition", ""))
	var parts := id.split(":")
	var type := parts[0] if parts[0] in ["n", "s"] else id
	_row("Only if", _choice(CONDITION_NAMES, type, func(v):
		var new_id: String = {"n": "n:hpPct:le:50", "s": "s:p:ge:1:fury"}.get(v, v)
		if v != "pip":
			row().erase("pip")
		elif not row().has("pip"):
			row()["pip"] = 1
		_set_and_rebuild("condition", new_id, "")))
	if type == "pip":
		_row("Pip", _spin(r.get("pip", 1), 0, 6, func(v): _set_value("pip", v)))
		return
	if type != "n" and type != "s":
		return
	var p := Array(parts)
	var put := func(i: int, v):
		p[i] = str(v)
		if type == "n":      # "pips" and "kinds" take a second number
			p.resize(5 if p[1] in ["pips", "kinds"] else 4)
			if p.size() == 5 and p[4] == null:
				p[4] = "1"
		_set_and_rebuild("condition", ":".join(PackedStringArray(p)))
	var box := HBoxContainer.new()
	if type == "n":
		var measures := {}
		for m in CondCount.MEASURES:
			measures[m] = str(CondCount.MEASURES[m].text).replace("%s", "N").replace("%d", "N")
		_row("Number", _choice(measures, p[1], func(v): put.call(1, v)))
		box.add_child(_choice({"le": "at most", "ge": "at least", "lt": "less than", "gt": "more than"}, p[2], func(v): put.call(2, v)))
		box.add_child(_spin(int(p[3]), 0, 999, func(v): put.call(3, v)))
		if p.size() > 4:
			box.add_child(_spin(int(p[4]), 0, 999, func(v): put.call(4, v)))
	else:
		var statuses := {}
		for s in CondStatus.statuses():
			statuses[s] = str(s).capitalize()
		box.add_child(_choice({"p": "You have", "e": "Enemy has"}, p[1], func(v): put.call(1, v)))
		box.add_child(_choice({"ge": "at least", "lt": "less than"}, p[2], func(v): put.call(2, v)))
		box.add_child(_spin(int(p[3]), 0, 999, func(v): put.call(3, v)))
		box.add_child(_choice(statuses, p[4], func(v): put.call(4, v)))
	_row("Compare", box)


func _build_counter(r: Dictionary) -> void:
	var c: Dictionary = r.get("counter", {})
	var mode := str(c.get("mode", ""))
	_row("Counter", _choice({"": "(none)", "down": "Counts down, breaks at 0", "up": "Works every Nth domino"}, mode, func(v):
		if v == "":
			row().erase("counter")
			row().erase("scales_with_counter")
			_set_and_rebuild("action", row().action)
		else:
			_set_and_rebuild("counter", {"mode": v, "start": 3} if v == "down" else {"mode": v, "every": 3, "event": "attack", "reset": "turn"})))
	if mode == "down":
		_row("Starts at", _spin(c.get("start", 3), 1, 99, func(v):
			row().counter["start"] = v
			_set_value("counter", row().counter)))
		_tick(form, "Amount is multiplied by the counter", r.get("scales_with_counter", false),
				func(on): _set_value("scales_with_counter", on, false))
	elif mode == "up":
		_row("Every", _spin(c.get("every", 3), 1, 99, func(v):
			row().counter["every"] = v
			_set_value("counter", row().counter)))
		_row("Counting", _choice({"attack": "Attacks", "skill": "Skills", "play": "Any domino"}, c.get("event", "play"), func(v):
			row().counter["event"] = v
			_set_value("counter", row().counter)))
		_tick(form, "Starts again every turn", c.get("reset", "") == "turn", func(on):
			if on:
				row().counter["reset"] = "turn"
			else:
				row().counter.erase("reset")
			_set_value("counter", row().counter))


func _build_adds(r: Dictionary) -> void:
	_heading("Adds (domino, copies, when, where)")
	var dominoes := {}
	for d in Dominoes.CATALOGUE:
		dominoes[str(d.name)] = str(d.name)
	var adds: Array = r.get_or_add("adds", [])
	for i in adds.size():
		var a: Dictionary = adds[i]
		var put := func(key: String, v):
			a[key] = v
			_set_value("adds", adds)
		var top := HBoxContainer.new()
		var pick := _choice(dominoes, a.domino, func(v): put.call("domino", v))
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(pick)
		top.add_child(_spin(a.copies, 1, 30, func(v): put.call("copies", v)))
		_button(top, "X", func():
			adds.remove_at(i)
			_set_and_rebuild("adds", adds))
		form.add_child(top)
		var bottom := HBoxContainer.new()
		bottom.add_child(_choice({"battle": "each battle", "turn": "each turn"}, a.when, func(v): put.call("when", v)))
		var where := _choice({"stack": "into stack", "top": "top of stack", "bottom": "bottom of stack", "hand": "into hand"},
				a.where, func(v): put.call("where", v))
		where.custom_minimum_size.x = 150
		bottom.add_child(where)
		_tick(bottom, "unless just played", a.get("unless_played", false), func(on):
			if on:
				a["unless_played"] = true
			else:
				a.erase("unless_played")
			_set_value("adds", adds))
		form.add_child(bottom)
	_button(form, "Add a domino", func():
		adds.append({"domino": "Strike", "copies": 1, "when": "battle", "where": "stack"})
		_set_and_rebuild("adds", adds))


func _show_preview() -> void:
	preview.clear()
	warn_l.text = ""
	picture_l.text = ""
	if current < 0:
		return
	var weapon := kind == "weapons"
	var relic = Relics.make(RelicSchema.to_row(row(), weapon))
	DominoText.fill_relic(preview, relic)
	var png := "images/%s/%s.png" % ["weapon_icons" if weapon else "artifact_icons", relic.id]
	picture_l.text = "Picture: %s%s" % [png, "" if Icons.relic_png(relic.id) != null else " (not there yet)"]
	var errs := RelicSchema.errors(row(), weapon)
	var warns := RelicSchema.warnings(row(), weapon)
	var lines := []
	if not errs.is_empty():
		lines.append("ERRORS\n" + "\n".join(errs))
	if not warns.is_empty():
		lines.append("WARNINGS\n" + "\n".join(warns))
	warn_l.text = "No warnings." if lines.is_empty() else "\n".join(lines)


func _scrolled(parent: Control, content: Control) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	parent.add_child(scroll)
	ScrollPager.attach(scroll)


func _heading(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(l)


func _row(text: String, c: Control) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 110
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(c)
	form.add_child(h)


func _spin(value, low: int, high: int, changed: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = low
	s.max_value = high
	s.rounded = true
	s.value = value
	s.value_changed.connect(func(v): changed.call(int(v)))
	return s


## A drop-down of {value: label}.
func _choice(options: Dictionary, value, changed: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.clip_text = true
	o.fit_to_longest_item = false
	o.custom_minimum_size.x = 90
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for key in options:
		o.add_item(options[key])
		o.set_item_metadata(o.item_count - 1, key)
		if key == value:
			o.select(o.item_count - 1)
	if not options.has(value):
		o.add_item("%s (unknown)" % value)
		o.set_item_metadata(o.item_count - 1, value)
		o.select(o.item_count - 1)
	o.item_selected.connect(func(i): changed.call(o.get_item_metadata(i)))
	return o


func _tick(parent: Control, text: String, on: bool, changed: Callable) -> void:
	var c := Button.new()      # ("[x]": the theme's empty check box cannot be seen on this background)
	c.toggle_mode = true
	c.button_pressed = on
	c.alignment = HORIZONTAL_ALIGNMENT_LEFT
	c.text = "%s %s" % ["[x]" if on else "[  ]", text]
	c.toggled.connect(func(now):
		c.text = "%s %s" % ["[x]" if now else "[  ]", text]
		changed.call(now))
	parent.add_child(c)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b
