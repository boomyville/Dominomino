extends Control
## Event editor (dev tool). Title screen > Developer > Event editor. Edits data/events.json: nothing is kept until Save,
## and saving only works when the game is run from the Godot editor. "Play event" shows the real event screen with a
## throwaway game, so taking an option only tells you what you would get.

const Game = preload("res://scripts/game.gd")
const Events = preload("res://scripts/events.gd")
const NullUI = preload("res://scripts/null_ui.gd")
const Characters = preload("res://scripts/characters.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")
const EventWindow = preload("res://scenes/event_window.tscn")
const Dominoes = preload("res://scripts/dominoes.gd")
const Relics = preload("res://scripts/relics/relics.gd")

const ART := "res://images/event_art"
## Reward kinds (rewards.gd) and the settings a new one starts with.
const KINDS := {
	"heal": {"v": 20, "pct": true}, "maxhp": {"v": 5}, "hurt": {"v": 10, "pct": true, "lethal": true}, "maxhp_loss": {"v": 3},
	"gems": {"v": 5}, "gems_loss": {"v": 5},
	"domino": {"n": 1, "of": 3, "skip": false, "title": "A gift", "sub": "Choose a domino."},
	"domino_many": {"of": 3, "min": 1, "max": 3, "title": "A gift", "sub": "Choose dominoes."},
	"gift": {"what": "Overpower", "title": "A gift"},
	"give_domino": {"what": "Sacrifice", "skip": false, "title": "A gift", "sub": "Take it."},
	"give_relic": {"what": "mark_of_valour", "skip": false, "title": "A gift", "sub": "Take it."},
	"relic": {"n": 1, "of": 1, "skip": false, "title": "A gift", "sub": "Take this artifact."},
	"upgrade_pick": {"n": 1, "skip": false}, "upgrade_random": {"n": 1},
	"downgrade_pick": {"n": 1, "skip": false}, "downgrade_random": {"n": 1},
	"remove_pick": {"n": 1, "skip": false}, "remove_random": {"n": 1},
	"reroll_pick": {"n": 1, "skip": false}, "reroll_random": {"n": 1},
	"uptick_pick": {"n": 1, "by": 1, "skip": false}, "pin_pick": {"pin": "top", "n": 1, "skip": false},
	"equip": {"n": 1, "of": 2, "skip": false, "title": "A gift", "sub": "Choose a weapon."},
}
## The fields of each reward kind (the settings rewards.gd reads).
const FIELDS := {
	"heal": ["v", "pct"], "maxhp": ["v", "pct"], "hurt": ["v", "pct", "lethal"], "maxhp_loss": ["v", "pct"],
	"gems": ["v"], "gems_loss": ["v"],
	"domino": ["n", "of", "rarity", "type", "skip", "title", "sub"],
	"domino_many": ["of", "min", "max", "rarity", "type", "title", "sub"],
	"gift": ["what", "title"], "give_domino": ["what", "skip", "title", "sub"], "give_relic": ["what", "skip", "title", "sub"],
	"relic": ["n", "of", "rarity", "skip", "title", "sub"], "equip": ["n", "of", "rarity", "wtype", "skip", "title", "sub"],
	"upgrade_pick": ["n", "skip", "title", "sub"], "upgrade_random": ["n"],
	"downgrade_pick": ["n", "min_level", "skip", "title", "sub"], "downgrade_random": ["n"],
	"remove_pick": ["n", "skip", "title", "sub"], "remove_random": ["n"],
	"reroll_pick": ["n", "skip", "title", "sub"], "reroll_random": ["n"],
	"uptick_pick": ["n", "by", "skip", "title", "sub"], "pin_pick": ["pin", "n", "upto", "skip", "title", "sub"],
}
const LABELS := {"v": "amount", "pct": "% of max HP", "lethal": "can kill", "n": "how many", "of": "choices", "min": "at least",
		"max": "at most", "rarity": "rarity", "type": "type", "wtype": "weapon", "what": "which", "skip": "can skip",
		"title": "window title", "sub": "window hint", "min_level": "lowest level", "by": "pips up", "pin": "stack", "upto": "up to"}
const BLANK := {"title": "New Event", "splash": "blessing", "text": "Something happens.", "npc": "", "talk": [],
		"pool": [], "offer": 2, "shuffle": false, "rolls": {}, "chance": {}, "acts": [], "categories": [], "options": {}}


## The screen of the throwaway game: it remembers what you were offered and takes the first choices.
class Spy extends NullUI:
	var offered := PackedStringArray()

	func choose(spec: Dictionary) -> Array:
		var names := PackedStringArray()
		for item in spec.items:
			if item is Dictionary:
				names.append(str(item.get("text", "?")).replace("[b]", "").replace("[/b]", "").replace("\n", ": "))
			elif "data" in item:
				names.append(str(item.data.title))
			else:
				names.append(str(item.title))
		offered.append("%s: %s" % [spec.title, ", ".join(names)])
		return _choose(spec)


var path := Events.PATH
var list: Dictionary = {}       # the working copy
var current := ""
var dirty := false
var _closing := false
var names := VBoxContainer.new()
var form := VBoxContainer.new()
var picture := TextureRect.new()
var warn_l := Label.new()
var status := Label.new()
var save_b: Button

var stage: Control = null       # the preview, over the editor (null = not playing)
var window: Control = null      # its event screen
var game = null                 # its throwaway game
var event_o: OptionButton
var class_o: OptionButton
var seed_s: SpinBox
var all_c: CheckBox
var note_l: Label
var _run := 0                   # which replay is on screen


static func open_over(tree: SceneTree) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 121
	var editor: Control = load("res://scripts/event_editor.gd").new()
	layer.add_child(editor)
	tree.root.add_child(layer)
	return editor


## Esc or Close: first leaves the preview. With unsaved changes it has to be pressed twice.
func close() -> void:
	if stage != null:
		stop()
		return
	if dirty and not _closing:
		_closing = true
		status.text = "Not saved. Close again to throw the changes away."
		return
	get_parent().queue_free()


func _exit_tree() -> void:
	Events.reload()      # the game plays the saved events again
	game = null


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _ready() -> void:
	theme = UiThemes.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background(self)
	var columns := HBoxContainer.new()
	columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	columns.add_theme_constant_override("separation", 10)
	add_child(columns)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 190
	columns.add_child(left)
	_scroll(left, names)
	_button(left, "New event", func(): add_event(BLANK))
	_button(left, "Copy", func(): add_event(list[current]) if current != "" else null)
	_button(left, "Delete", delete_event)

	_scroll(columns, form).size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 220
	columns.add_child(right)
	picture.custom_minimum_size = Vector2(220, 124)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right.add_child(picture)
	_button(right, "Play event", play)
	warn_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scroll(right, warn_l)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(status)
	save_b = _button(right, "Save", save)
	_button(right, "Close", close)
	if path.begins_with("res://") and not OS.has_feature("editor"):
		save_b.disabled = true
		status.text = "Saving works only when the game is run from the Godot editor."

	list = Events.load_file(path)
	select(list.keys()[0] if not list.is_empty() else "")


func select(id: String) -> void:
	current = id
	_build_names()
	_build_form()
	_refresh()


func add_event(from: Dictionary) -> void:
	var id := "event"
	var n := 1
	while list.has("%s_%d" % [id, n]):
		n += 1
	id = "%s_%d" % [id, n]
	var def := from.duplicate(true)
	# option ids are unique over all events, so a copy gets its own
	var renamed := {}
	var options := {}
	for old in def.options:
		renamed[old] = "%s_%s" % [id, old]
		options[renamed[old]] = def.options[old]
	def.options = options
	def.pool = def.pool.map(func(o): return renamed.get(o, o))
	var chance := {}
	for old in def.chance:
		chance[renamed.get(old, old)] = def.chance[old]
	def.chance = chance
	for f in def.get("follow", {}).values():
		f.options = f.options.map(func(o): return renamed.get(o, o))
	if from != BLANK:
		def.title = "%s copy" % def.title
	list[id] = def
	if def.options.is_empty():
		current = id
		add_option()
	_changed()
	select(id)


func delete_event() -> void:
	if current == "":
		return
	list.erase(current)
	_changed()
	select(list.keys()[0] if not list.is_empty() else "")


func add_option() -> void:
	var def: Dictionary = list[current]
	var n := 1
	while def.options.has("%s_opt_%d" % [current, n]):
		n += 1
	var id := "%s_opt_%d" % [current, n]
	def.options[id] = {"name": "New option", "text": "Gain 5 gems.", "slots": [{"k": "gems", "v": 5}]}
	def.pool.append(id)
	_changed()


func delete_option(id: String) -> void:
	var def: Dictionary = list[current]
	def.options.erase(id)
	def.pool.erase(id)
	def.chance.erase(id)
	for f in def.get("follow", {}).values():
		f.options.erase(id)
	_changed()
	_build_form.call_deferred()


func save() -> void:
	for id in list:
		var wrong := Events.errors(list[id])
		if not wrong.is_empty():
			status.text = "Not saved. %s: %s" % [list[id].title, ", ".join(wrong)]
			return
	var err := Events.save(list, path)
	dirty = err != OK
	status.text = "Saved." if err == OK else "Could not save (%s)." % error_string(err)


func _changed() -> void:
	dirty = true
	_closing = false
	status.text = "Not saved yet."
	_refresh()


func _refresh() -> void:
	picture.texture = null
	warn_l.text = ""
	if current == "":
		return
	var def: Dictionary = list[current]
	var art := "%s/%s.png" % [ART, def.splash]
	if ResourceLoader.exists(art):
		picture.texture = load(art)
	var wrong := Events.errors(def)
	if picture.texture == null:
		wrong.append("no picture '%s'" % def.splash)
	if def.pool.size() < def.offer:
		wrong.append("it offers %d but has %d options" % [def.offer, def.pool.size()])
	warn_l.text = "\n".join(PackedStringArray(wrong))


func _build_names() -> void:
	_empty(names)
	for id in list:
		var b := _button(names, str(list[id].title), select.bind(id))
		b.clip_text = true
		b.toggle_mode = true
		b.button_pressed = id == current


func _build_form() -> void:
	_empty(form)
	if current == "":
		return
	var def: Dictionary = list[current]
	_line(form, "Title", str(def.title), func(t):
		def.title = t
		_build_names.call_deferred())
	_text(form, "Description", str(def.text), func(t): def.text = t)

	var art_o := OptionButton.new()
	for f in ResourceLoader.list_directory(ART):
		if f.ends_with(".png") and not f.ends_with("_bust.png"):
			art_o.add_item(f.get_basename())
			if f.get_basename() == def.splash:
				art_o.select(art_o.item_count - 1)
	art_o.item_selected.connect(func(i):
		def.splash = art_o.get_item_text(i)
		_changed())
	_row(form, "Background", art_o)

	var busts := [""]
	for f in ResourceLoader.list_directory(ART):
		if f.ends_with("_bust.png") and f != "player_bust.png":
			busts.append(f.trim_suffix("_bust.png"))
	_choice(form, "NPC picture", busts, str(def.npc), func(v): def.npc = v, "none")
	_build_categories(def)

	_spin(form, "Options offered", def.offer, 1, 8, 1, func(v): def.offer = int(v))
	_check(form, "Shuffle the options", def.shuffle, func(on): def.shuffle = on)
	_line(form, "Acts (empty = all)", ", ".join(PackedStringArray(def.acts.map(func(a): return str(a)))), func(t):
		def.acts = Array(t.split(",", false)).filter(func(a): return a.strip_edges().is_valid_int()).map(func(a): return int(a.strip_edges())))
	_check(form, "Holds an artifact ({artifact_title} in texts)", def.get("holds_artifact", false), func(on): _flag(def, "holds_artifact", on))
	_build_rolls(def)

	for id in def.options:
		_build_option(def, id)
	_button(form, "+ Option", func():
		add_option()
		_build_form.call_deferred())
	for f in def.get("follow", {}):
		_build_follow(def, f)
	_button(form, "+ Follow-up", func():
		add_follow()
		_build_form.call_deferred())


## The classes that meet the event: typed with commas, or added from the drop-down. One matching category is enough.
func _build_categories(def: Dictionary) -> void:
	var row := HBoxContainer.new()
	var edit := LineEdit.new()
	edit.text = ", ".join(PackedStringArray(def.get("categories", [])))
	edit.placeholder_text = "empty = every class"
	edit.tooltip_text = "A class with at least one of these meets the event."
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var apply := func(t: String):
		var have := []
		for part in t.split(",", false):
			var c := part.strip_edges().to_lower()
			if c != "" and not have.has(c):
				have.append(c)
		def.categories = have
		_changed()
	edit.text_changed.connect(apply)
	row.add_child(edit)
	var add := OptionButton.new()
	add.add_item("Add...")
	for c in Events.CATEGORIES:
		add.add_item(c)
	add.item_selected.connect(func(i):
		if i > 0:
			var now := edit.text.strip_edges().trim_suffix(",")
			edit.text = add.get_item_text(i) if now == "" else "%s, %s" % [now, add.get_item_text(i)]
			apply.call(edit.text)
			edit.text = ", ".join(PackedStringArray(def.categories))
			add.select(0))
	row.add_child(add)
	_row(form, "Only for", row)


func _build_option(def: Dictionary, id: String) -> void:
	var o: Dictionary = def.options[id]
	form.add_child(HSeparator.new())
	_label(form, id)
	_check(form, "Offered at the start (off: only as a follow-up)", def.pool.has(id), func(on):
		def.pool.erase(id)
		if on:
			def.pool.append(id))
	_line(form, "Name", str(o.name), func(t): o.name = t)
	_spin(form, "Chance to appear", def.chance.get(id, 1.0), 0.0, 1.0, 0.05, func(v):
		if v >= 1.0:
			def.chance.erase(id)
		else:
			def.chance[id] = v)
	_spin(form, "Dominoes needed", o.get("need", 0), 0, 99, 1, func(v): _flag(o, "need", int(v)))
	_spin(form, "Upgraded needed", o.get("need_upgraded", 0), 0, 99, 1, func(v): _flag(o, "need_upgraded", int(v)))
	_choice(form, "Then", [""] + def.get("follow", {}).keys(), str(o.get("then", "")), func(v): _flag(o, "then", v), "event ends")
	_check(form, "Needs the held artifact", o.get("needs_artifact", false), func(on): _flag(o, "needs_artifact", on))
	_check(form, "Is an upgrade (never offered with another)", o.get("group", "") == "upgrade", func(on): _flag(o, "group", "upgrade" if on else ""))
	var bodies: Array = o.get("variants", [o])
	for i in bodies.size():
		var body: Dictionary = bodies[i]
		if o.has("variants"):
			_label(form, "Variant %d (picked by roll '%s')" % [i, o.by])
		_text(form, "Text", str(body.text), func(t): body.text = t)
		for slot in body.slots:
			_build_slot(body, slot)
		_button(form, "+ Reward", func():
			body.slots.append(_new_slot("gems"))
			_changed()
			_build_form.call_deferred())
	_button(form, "Delete option", delete_option.bind(id))


func _build_slot(body: Dictionary, slot: Dictionary) -> void:
	var row := HBoxContainer.new()
	form.add_child(row)
	var kind := OptionButton.new()
	for k in KINDS:
		kind.add_item(k)
		if k == slot.k:
			kind.select(kind.item_count - 1)
	kind.item_selected.connect(func(i):
		var fresh := _new_slot(kind.get_item_text(i))
		slot.clear()
		slot.merge(fresh)
		_changed()
		_build_form.call_deferred())
	row.add_child(kind)
	_button(row, "X", func():
		body.slots.erase(slot)
		_changed()
		_build_form.call_deferred())
	var fields := HFlowContainer.new()
	form.add_child(fields)
	for key in FIELDS.get(slot.k, []):
		_field(fields, slot, key)


## One setting of a reward. An empty or unticked one is left out of the file (rewards.gd then uses its default).
func _field(parent: Control, slot: Dictionary, key: String) -> void:
	var box := HBoxContainer.new()
	parent.add_child(box)
	if key in ["pct", "lethal", "skip", "upto"]:
		_check(box, LABELS[key], slot.get(key, false), func(on):
			if key == "skip":
				slot[key] = on      # "not said" and "no" differ here
			else:
				_flag(slot, key, on))
		return
	_label(box, LABELS[key])
	var choices := []
	match key:
		"rarity": choices = ["", "c", "u", "r"]
		"type": choices = ["", "attack", "skill"]
		"wtype": choices = ["", "sword", "spear", "axe", "bow", "wand"]
		"pin": choices = ["top", "bottom"]
		"what":
			if slot.k == "give_relic":
				choices = ["{artifact}"] + (Relics.build() + Relics.build_weapons()).map(func(r): return r.id)
			else:
				choices = Dominoes.TY.map(func(t): return t.n)
	if not choices.is_empty():
		var o := _options(choices, str(slot.get(key, "")), "any")
		o.item_selected.connect(func(i):
			_flag(slot, key, o.get_item_metadata(i))
			_changed())
		box.add_child(o)
		return
	var e := LineEdit.new()
	e.set_meta("key", key)
	e.text = str(slot.get(key, ""))
	e.custom_minimum_size.x = 330 if key == "sub" else (180 if key == "title" else 110)
	var words: bool = key in ["title", "sub"]
	if not words:
		e.placeholder_text = "number"
		e.tooltip_text = "A number, or {roll name}."
	e.text_changed.connect(func(t: String):
		var v := t.strip_edges()
		if v == "":
			slot.erase(key)
		elif words:
			slot[key] = t
		elif v.is_valid_int():
			slot[key] = int(v)
		elif v.begins_with("{") and v.ends_with("}"):
			slot[key] = v
		else:
			status.text = "'%s' is not a number or {roll name}." % t
			return
		_changed())
	box.add_child(e)


## Set a setting, or take it out when it says nothing (false, 0, "").
func _flag(d: Dictionary, key: String, v) -> void:
	if (v is bool and not v) or (v is int and v == 0) or (v is String and v == ""):
		d.erase(key)
	else:
		d[key] = v


func _build_rolls(def: Dictionary) -> void:
	_label(form, "Rolls: numbers picked when the event starts, used as {name}")
	for roll in def.rolls:
		var row := HBoxContainer.new()
		form.add_child(row)
		var named := [roll]      # the name can change while you type
		var e := LineEdit.new()
		e.text = roll
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		e.text_changed.connect(func(t: String):
			if t == "" or def.rolls.has(t):
				return
			var renamed := {}
			for k in def.rolls:
				renamed[t if k == named[0] else k] = def.rolls[k]
			def.rolls = renamed
			named[0] = t
			_changed())
		row.add_child(e)
		for i in 2:
			_label(row, "from" if i == 0 else "to")
			var s := SpinBox.new()
			s.max_value = 999
			s.value = def.rolls[roll][i]
			s.value_changed.connect(func(v):
				def.rolls[named[0]][i] = int(v)
				_changed())
			row.add_child(s)
		_button(row, "X", func():
			def.rolls.erase(named[0])
			_changed()
			_build_form.call_deferred())
	_button(form, "+ Roll", func():
		var n := 1
		while def.rolls.has("roll_%d" % n):
			n += 1
		def.rolls["roll_%d" % n] = [1, 5]
		_changed()
		_build_form.call_deferred())


## A follow-up: what is said after an option whose "Then" names it, and what you can do next.
func _build_follow(def: Dictionary, f: String) -> void:
	var follow: Dictionary = def.follow[f]
	form.add_child(HSeparator.new())
	_label(form, "Follow-up: " + f)
	_text(form, "Text", str(follow.text), func(t): follow.text = t)
	_label(form, "Its options")
	var box := HFlowContainer.new()
	form.add_child(box)
	for id in def.options:
		_check(box, id, follow.options.has(id), func(on):
			follow.options.erase(id)
			if on:
				follow.options.append(id))
	_button(form, "Delete follow-up", func():
		delete_follow(f)
		_build_form.call_deferred())


func add_follow() -> void:
	var def: Dictionary = list[current]
	if not def.has("follow"):
		def["follow"] = {}
	var n := 1
	while def.follow.has("follow_%d" % n):
		n += 1
	def.follow["follow_%d" % n] = {"text": "What now?", "options": []}
	_changed()


func delete_follow(f: String) -> void:
	var def: Dictionary = list[current]
	def.follow.erase(f)
	for o in def.options.values():
		if o.get("then", "") == f:
			o.erase("then")
	_changed()


func _new_slot(kind: String) -> Dictionary:
	var slot := {"k": kind}
	slot.merge(KINDS[kind].duplicate(true))
	return slot


# ---- the preview ----

## Show the current event as the game does, over the editor.
func play() -> void:
	if current == "" or not Events.errors(list[current]).is_empty():
		status.text = "Fix the warnings first."
		return
	stage = Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(stage)
	_background(stage)
	var bar := HBoxContainer.new()
	bar.z_index = 1
	bar.position = Vector2(6, 6)
	event_o = OptionButton.new()
	for id in list:
		event_o.add_item(str(list[id].title))
		if id == current:
			event_o.select(event_o.item_count - 1)
	event_o.item_selected.connect(func(i):
		select(list.keys()[i])
		replay())
	bar.add_child(event_o)
	class_o = OptionButton.new()
	for id in Characters.LIST:
		class_o.add_item(id)
	class_o.item_selected.connect(func(_i): replay())
	bar.add_child(class_o)
	seed_s = SpinBox.new()
	seed_s.max_value = 999999
	seed_s.value = 1
	seed_s.prefix = "seed"
	seed_s.value_changed.connect(func(_v): replay())
	bar.add_child(seed_s)
	all_c = CheckBox.new()
	all_c.text = "All options"
	all_c.toggled.connect(func(_on): replay())
	bar.add_child(all_c)
	_button(bar, "Replay", replay)
	_button(bar, "Back", stop)
	note_l = Label.new()
	note_l.position = Vector2(8, 46)
	note_l.size = Vector2(944, 0)
	note_l.z_index = 1
	note_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stage.add_child(bar)
	stage.add_child(note_l)
	replay()


func stop() -> void:
	_run += 1
	if stage != null:
		remove_child(stage)
		stage.queue_free()
		stage = null
		window = null
		game = null


## Start the event again with a new throwaway game.
func replay() -> void:
	_run += 1
	var run := _run
	if window != null:
		stage.remove_child(window)
		window.queue_free()
		window = null
	var def: Dictionary = list[current]
	if not Events.errors(def).is_empty():
		note_l.text = "This event has mistakes: fix them first."
		return
	Events.LIST = list.duplicate()      # play what is on screen, saved or not
	Events.UPGRADES = Events._upgrade_ids()
	game = Game.new()
	game.character = class_o.get_item_text(class_o.selected)
	game.new_game(int(seed_s.value))
	game.ui = Spy.new()
	game.pl.hp = ceili(game.pl.max_hp * 0.6)     # hurt and with some gems, so heals and prices can be taken
	game.gems = maxi(game.gems, 20)
	game.event = Events.make(game, current, 1)
	if all_c.button_pressed:
		var every := []
		for id in def.options:
			var o := Events._option(game, id, 0, 0, game.event)
			if not o.slots.is_empty():
				every.append(o)
		game.event.options = every
	var who := "You: %d/%d HP, %d gems." % [game.pl.hp, game.pl.max_hp, game.gems]
	if not Events.for_class(def, game.player_categories()):
		who += " This class never meets this event in a run."
	note_l.text = who
	window = EventWindow.instantiate()
	stage.add_child(window)
	stage.move_child(window, 1)
	_walk(run)


## The same steps as Game._run_event, telling what each option would give.
func _walk(run: int) -> void:
	var g = game
	var screen = window
	var first := true
	while run == _run and not g.event.options.is_empty():
		var c: int = await screen.ask(g, first)
		if run != _run:
			return
		first = false
		var before := _snapshot(g)
		g.ui.offered.clear()
		var res: Dictionary = await Events.claim(g, g.event.options[c])
		var told := PackedStringArray(["PREVIEW, nothing is kept."])
		told.append_array(g.ui.offered)
		told.append_array(_difference(before, _snapshot(g)))
		if g.ended:
			told.append("This would end the run.")
		note_l.text = "\n".join(told)
		if res.next.is_empty() or g.ended:
			await screen.say(str(res.text) if str(res.text) != "" else "The event is over.")
			if run == _run:
				screen.close()
			return
		g.event.options = res.next
		g.event.say = str(res.text)


func _snapshot(g) -> Dictionary:
	var dominoes := {}
	for d in g.collection:
		var pips := ["?" if d.a < 0 else str(d.a), "?" if d.b < 0 else str(d.b)]     # -1: rolled in battle
		dominoes[d] = "%s %s|%s (level %d%s)" % [d.data.title, pips[0], pips[1], d.data.level, ", " + d.pin if d.pin != "" else ""]
	return {"HP": g.pl.hp, "Max HP": g.pl.max_hp, "Gems": g.gems, "dominoes": dominoes,
			"relics": (g.relics + g.stored_relics).map(func(r): return str(r.title))}


func _difference(a: Dictionary, b: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for k in ["HP", "Max HP", "Gems"]:
		if a[k] != b[k]:
			out.append("%s: %d -> %d" % [k, a[k], b[k]])
	for d in b.dominoes:
		if not a.dominoes.has(d):
			out.append("Gained " + b.dominoes[d])
		elif a.dominoes[d] != b.dominoes[d]:
			out.append("Changed %s -> %s" % [a.dominoes[d], b.dominoes[d]])
	for d in a.dominoes:
		if not b.dominoes.has(d):
			out.append("Lost " + a.dominoes[d])
	for r in b.relics:
		if not a.relics.has(r):
			out.append("Artifact: " + r)
	return out


# ---- small widgets ----

func _background(parent: Control) -> void:
	var bg := ColorRect.new()
	bg.color = UiThemes.pal().clear
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(bg)


func _scroll(parent: Control, child: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(child)
	parent.add_child(scroll)
	return scroll


func _empty(box: Control) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _label(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	parent.add_child(l)


func _row(parent: Control, label: String, field: Control) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 120
	row.add_child(l)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)
	parent.add_child(row)


func _line(parent: Control, label: String, value: String, apply: Callable) -> void:
	var e := LineEdit.new()
	e.text = value
	e.text_changed.connect(func(t):
		apply.call(t)
		_changed())
	_row(parent, label, e)


func _text(parent: Control, label: String, value: String, apply: Callable) -> void:
	var e := TextEdit.new()
	e.text = value
	e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	e.custom_minimum_size.y = 96
	e.text_changed.connect(func():
		apply.call(e.text)
		_changed())
	_row(parent, label, e)


## A drop-down of values ("" shows as `none`). A value that is not among them is added, so it is not lost.
func _options(values: Array, value: String, none: String) -> OptionButton:
	var o := OptionButton.new()
	var all := values.duplicate()
	if not all.has(value) and value != "":
		all.append(value)
	for v in all:
		o.add_item(none if str(v) == "" else str(v))
		o.set_item_metadata(o.item_count - 1, v)
		if str(v) == value:
			o.select(o.item_count - 1)
	return o


func _choice(parent: Control, label: String, values: Array, value: String, apply: Callable, none: String) -> void:
	var o := _options(values, value, none)
	o.item_selected.connect(func(i):
		apply.call(o.get_item_metadata(i))
		_changed())
	_row(parent, label, o)


func _spin(parent: Control, label: String, value: float, low: float, high: float, step: float, apply: Callable) -> void:
	var s := SpinBox.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = value
	s.value_changed.connect(func(v):
		apply.call(v)
		_changed())
	_row(parent, label, s)


func _check(parent: Control, label: String, on: bool, apply: Callable) -> void:
	var c := Button.new()      # not a CheckBox: an empty box cannot be seen on this theme
	c.toggle_mode = true
	c.button_pressed = on
	c.text = ("[x] " if on else "[  ] ") + label
	c.alignment = HORIZONTAL_ALIGNMENT_LEFT
	c.toggled.connect(func(v):
		c.text = ("[x] " if v else "[  ] ") + label
		apply.call(v)
		_changed())
	parent.add_child(c)
