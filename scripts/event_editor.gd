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
}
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

	_build_categories(def)

	_spin(form, "Options offered", def.offer, 1, 8, 1, func(v): def.offer = int(v))
	_check(form, "Shuffle the options", def.shuffle, func(on): def.shuffle = on)
	_json(form, "Acts ([] = all)", def.acts, func(v): def.acts = v)
	_json(form, "Rolls {name: [lo, hi]}", def.rolls, func(v): def.rolls = v)

	for id in def.options:
		_build_option(def, id)
	_button(form, "+ Option", func():
		add_option()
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
	var rest := slot.duplicate()
	rest.erase("k")
	var edit := LineEdit.new()
	edit.text = JSON.stringify(rest, "", false)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.text_changed.connect(func(t):
		var v = JSON.parse_string(t)
		if v is Dictionary:
			var k: String = slot.k
			slot.clear()
			slot["k"] = k
			slot.merge(Events.Enemies._whole(v))
			_changed()
		else:
			status.text = "That reward is not valid yet: %s" % t)
	row.add_child(edit)
	_button(row, "X", func():
		body.slots.erase(slot)
		_changed()
		_build_form.call_deferred())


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
	e.custom_minimum_size.y = 74
	e.text_changed.connect(func():
		apply.call(e.text)
		_changed())
	_row(parent, label, e)


func _json(parent: Control, label: String, value, apply: Callable) -> void:
	var e := LineEdit.new()
	e.text = JSON.stringify(value, "", false)
	e.text_changed.connect(func(t):
		var v = JSON.parse_string(t)
		if typeof(v) == typeof(value):
			apply.call(Events.Enemies._whole(v))
			_changed())
	_row(parent, label, e)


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
