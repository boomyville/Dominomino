extends Control
## Enemy creator (dev tool). Title screen > Developer > Enemy creator. Edits data/enemies.json: nothing is kept until
## Save, and saving only works when the game is run from the Godot editor.

const Game = preload("res://scripts/game.gd")
const Enemies = preload("res://scripts/enemies.gd")
const Behaviours = preload("res://scripts/enemy_behaviours.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Actor = preload("res://scripts/anim/actor.gd")
const AnimSprite = preload("res://scripts/anim/anim_sprite.gd")
const SpriteDefs = preload("res://scripts/anim/sprite_defs.gd")
const DeathFx = preload("res://scripts/anim/death_fx.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")
const SimRunner = preload("res://scripts/sim/sim_runner.gd")
const EnemyRating = preload("res://scripts/sim/enemy_rating.gd")

const LABELS := {"hp": "Starting HP", "max_hp": "Max HP", "lives": "Lives", "energy": "Energy", "plays": "Plays per turn",
		"opening": "Opening draw", "draw": "Draw per turn", "hand": "Hand size"}
const NEW_ENEMY := {"name": "New Enemy", "acts": [1, 3], "hp": 40, "max_hp": 40, "lives": 1, "player_lives": true,
		"energy": 8, "plays": 2, "opening": 2, "draw": 2, "hand": 8, "primary": "attack_first", "secondary": "defend_first",
		"death": "dust", "pool": [["Strike", 1, 6], ["Block", 1, 6]], "relics": []}


## The character, drawn large, playing the chosen pose over and over.
class Preview extends Control:
	var actor
	var pose := "idle"

	func show_sprite(sprite_name: String) -> void:
		actor = Actor.new("c", null)
		actor.sprite = SpriteDefs.enemy_art(sprite_name, "")
		play(pose)

	func play(pn: String) -> void:
		pose = pn
		if actor != null:
			actor.set_pose(pn, 1.0)

	func _process(_delta: float) -> void:
		if actor != null and Time.get_ticks_msec() - actor.pose_t0 > (actor.sprite.length(pose) + 0.5) * 1000.0:
			play(pose)
		queue_redraw()

	func _draw() -> void:
		if actor != null:      # (the node is scaled 2x, as on the board)
			actor.draw(self, size / 2.0 - actor.sprite.shift + Vector2(0, 34), Vector2.RIGHT, 1.0)


var path := Enemies.PATH
var list: Dictionary = {}       # the working copy
var current := ""
var dirty := false
var game = Game.new()           # only reads dominoes
var fresh := {}                 # ids made here: named after the enemy when saved
var _closing := false
var names := VBoxContainer.new()
var form := VBoxContainer.new()
var preview := Preview.new()
var pose_o := OptionButton.new()
var warn_l := Label.new()
var status := Label.new()
var save_b: Button
var rate_b: Button
var rating_l := Label.new()
var runner = SimRunner.new()
var rating_id := ""             # the enemy being rated, "" when none
var rating_def: Dictionary = {} # ... as it was when the rating started
var seeds := EnemyRating.SEEDS  # fights per deck (tests use fewer)


static func open_over(tree: SceneTree) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 121
	var creator: Control = load("res://scripts/enemy_creator.gd").new()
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


func _exit_tree() -> void:
	if runner.running:
		runner.stop()
	Enemies.LIST.erase(EnemyRating.ID)
	game = null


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
	left.custom_minimum_size.x = 230
	columns.add_child(left)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(names)
	left.add_child(scroll)
	_button(left, "New enemy", func(): add_enemy(NEW_ENEMY))
	_button(left, "Copy", func(): add_enemy(list[current]) if current != "" else null)
	_button(left, "Delete", delete_enemy)

	var middle := ScrollContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(form)
	columns.add_child(middle)

	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 300
	columns.add_child(right)
	var frame := Control.new()
	frame.custom_minimum_size = Vector2(300, 150)
	frame.clip_contents = true
	preview.size = Vector2(150, 75)
	preview.scale = Vector2(2, 2)
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(preview)
	right.add_child(frame)
	pose_o.item_selected.connect(func(i): preview.play(SpriteDefs.POSES[i]))
	right.add_child(pose_o)
	rating_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(rating_l)
	_button(right, "Try it", try_it)
	rate_b = _button(right, "Rate difficulty", rate)
	add_child(runner)
	runner.progress.connect(func(n): status.text = "Fight %d of %d" % [n, runner.config.max_cycles])
	runner.finished.connect(_rated)
	var warn_scroll := ScrollContainer.new()
	warn_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	warn_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	warn_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	warn_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn_scroll.add_child(warn_l)
	right.add_child(warn_scroll)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(status)
	save_b = _button(right, "Save", save)
	_button(right, "Close", close)
	if path.begins_with("res://") and not OS.has_feature("editor"):
		save_b.disabled = true
		status.text = "Saving works only when the game is run from the Godot editor."

	list = Enemies.load_file(path)
	select(list.keys()[0] if not list.is_empty() else "")


func select(id: String) -> void:
	current = id
	_build_names()
	_build_form()
	_show_sprite()


func add_enemy(from: Dictionary) -> void:
	var def := from.duplicate(true)
	if from != NEW_ENEMY:
		def.name = "%s copy" % def.name
	var id := _free_id(str(def.name))
	list[id] = def
	fresh[id] = true
	_changed()
	select(id)


func delete_enemy() -> void:
	if current == "":
		return
	list.erase(current)
	fresh.erase(current)
	_changed()
	select(list.keys()[0] if not list.is_empty() else "")


## Fight the enemy on screen in the battle sandbox (it need not be saved), then come back here.
func try_it() -> void:
	if current == "":
		return
	if not Enemies.errors(list[current]).is_empty():
		status.text = "Fix the errors first."
		return
	var main = get_tree().current_scene
	if main != null and main.has_method("try_enemy"):
		main.try_enemy(list[current], self)


## Let the simulator fight the enemy on screen; press again to stop.
func rate() -> void:
	if runner.running:
		rating_id = ""          # stopped: half a rating is thrown away
		runner.stop()
		return
	if current == "":
		return
	if not Enemies.errors(list[current]).is_empty():
		status.text = "Fix the errors first."
		return
	rating_id = current
	rating_def = list[current].duplicate(true)
	rate_b.text = "Stop rating"
	status.text = "Rating... the first fights take a while."
	runner.start(EnemyRating.config(rating_def, seeds))


func _rated() -> void:
	rate_b.text = "Rate difficulty"
	var result := EnemyRating.summary(rating_def, runner.fights)
	if rating_id == "" or not list.has(rating_id) or result.is_empty():
		status.text = "Rating stopped."
		return
	list[rating_id]["rating"] = result
	rating_id = ""
	_changed()
	status.text = "Rated. Save to keep it."
	_build_names()
	_show_warnings()


## Write the file. Battles started after this use it.
func save() -> void:
	for id in list:
		var wrong := Enemies.errors(list[id])
		if not wrong.is_empty():
			status.text = "Not saved. %s: %s" % [list[id].get("name", id), ", ".join(wrong)]
			return
	var out := {}
	for id in list:
		var key: String = id
		if fresh.has(id):
			var others := list.duplicate()
			others.erase(id)
			others.merge(out)
			key = _free_id(str(list[id].name), others)
		if current == id:
			current = key
		out[key] = list[id]
	var err := Enemies.save(out, path)
	if err != OK:
		status.text = "Could not save (error %d)." % err
		return
	list = out
	fresh.clear()
	dirty = false
	if path == Enemies.PATH:
		Enemies.LIST = out.duplicate(true)
	_build_names()
	status.text = "Saved."


func _free_id(dname: String, taken: Dictionary = list) -> String:
	var base := dname.to_lower().strip_edges().replace(" ", "_").validate_filename()
	if base == "":
		base = "enemy"
	var id := base
	var n := 2
	while taken.has(id):
		id = "%s_%d" % [base, n]
		n += 1
	return id


func _changed() -> void:
	dirty = true
	_closing = false
	status.text = "Not saved yet."


func _set_value(key: String, v) -> void:
	list[current][key] = v
	_changed()
	_show_warnings()
	if key == "name":
		_build_names()
	if key == "sprite":
		_show_sprite()


func _build_names() -> void:
	for c in names.get_children():
		names.remove_child(c)
		c.queue_free()
	for id in list:
		var label := str(list[id].get("name", id))
		if list[id].has("rating"):
			label = "%d%s  %s" % [list[id].rating.score, "?" if EnemyRating.is_old(list[id]) else "", label]
		var b := _button(names, label, select.bind(id))
		b.clip_text = true
		b.toggle_mode = true
		b.button_pressed = id == current


func _build_form() -> void:
	for c in form.get_children():
		form.remove_child(c)
		c.queue_free()
	_show_warnings()
	if current == "":
		return
	var def: Dictionary = list[current]
	var name_e := LineEdit.new()
	name_e.text = str(def.name)
	name_e.text_changed.connect(func(t): _set_value("name", t))
	_row("Name", name_e)
	for i in 2:
		_row(["First act", "Last act"][i], _spin(def.acts[i], 1, 9, func(v):
			def.acts[i] = v
			_set_value("acts", def.acts)))
	for key in LABELS:
		_row(LABELS[key], _spin(def[key], 0 if key in ["opening", "draw"] else 1, 999, func(v): _set_value(key, v)))
	var like := CheckBox.new()
	like.text = "Loses a life on a turn it plays nothing"
	like.button_pressed = def.get("player_lives", false)
	like.toggled.connect(func(on): _set_value("player_lives", on))
	form.add_child(like)

	var behaviours := {"": "(none: random)"}
	for b in Behaviours.LIST:
		behaviours[b] = "%s: %s" % [Behaviours.LIST[b].name, Behaviours.LIST[b].text]
	_row("First choice", _choice(behaviours, def.get("primary", ""), func(v): _set_value("primary", v)))
	_row("Second choice", _choice(behaviours, def.get("secondary", ""), func(v): _set_value("secondary", v)))
	var deaths := {}
	for d in DeathFx.TYPES:
		deaths[d] = d
	_row("Death", _choice(deaths, def.get("death", "fade"), func(v): _set_value("death", v)))
	var sprites := {"": "(shared enemy sprite)"}
	for s in SpriteDefs.enemy_art_names():
		sprites[s] = s
	_row("Sprite", _choice(sprites, def.get("sprite", ""), func(v): _set_value("sprite", v)))

	_heading("Dominoes (domino, level, copies)")
	var dominoes := {}
	for r in Dominoes.CATALOGUE:
		var usable: bool = Enemies.warnings(game, _probe(str(r.name))).is_empty()
		dominoes[str(r.name)] = str(r.name) if usable else "%s (enemy can't use)" % r.name
	for i in def.pool.size():
		var row: Array = def.pool[i]
		var h := HBoxContainer.new()
		var pick := _choice(dominoes, row[0], func(v):
			row[0] = v
			row[1] = mini(row[1], game.foe_domino(v, 0).data.max_level())
			_changed()
			_build_form.call_deferred())
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(pick)
		h.add_child(_spin(row[1], 0, game.foe_domino(row[0], 0).data.max_level(), func(v):
			row[1] = v
			_set_value("pool", def.pool)))
		h.add_child(_spin(row[2], 1, 99, func(v):
			row[2] = v
			_set_value("pool", def.pool)))
		_button(h, "X", _remove_row.bind(def.pool, i))
		form.add_child(h)
	_button(form, "Add domino", func():
		def.pool.append(["Strike", 1, 1])
		_changed()
		_build_form.call_deferred())

	_heading("Artifacts and weapons")
	var gear := {}
	for r in Relics.build_weapons() + Relics.build():
		gear[r.id] = r.title
	var worn: Array = def.get_or_add("relics", [])
	for i in worn.size():
		var h := HBoxContainer.new()
		var pick := _choice(gear, worn[i], func(v):
			worn[i] = v
			_set_value("relics", worn))
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(pick)
		_button(h, "X", _remove_row.bind(worn, i))
		form.add_child(h)
	_button(form, "Add artifact or weapon", func():
		worn.append("unique_armour")
		_changed()
		_build_form.call_deferred())


func _remove_row(rows: Array, i: int) -> void:
	rows.remove_at(i)
	_changed()
	_build_form.call_deferred()


## A plain enemy with just this domino, to ask whether an enemy can use it.
func _probe(dname: String) -> Dictionary:
	var def := NEW_ENEMY.duplicate(true)
	def.pool = [[dname, 1, 1]]
	return def


func _show_warnings() -> void:
	if current == "":
		warn_l.text = "No enemy. Battles use the plain Hare."
		rating_l.text = ""
		return
	var def: Dictionary = list[current]
	rating_l.text = EnemyRating.text(def)
	var found := Enemies.errors(def)
	if found.is_empty():
		found = Enemies.warnings(game, def)
	warn_l.text = "No warnings." if found.is_empty() else "WARNINGS\n" + "\n".join(found)


func _show_sprite() -> void:
	preview.visible = current != ""
	if current == "":
		return
	preview.show_sprite(str(list[current].get("sprite", "")))
	var chosen := maxi(0, pose_o.selected)
	pose_o.clear()
	for pn in SpriteDefs.POSES:
		var sprite = preview.actor.sprite
		var note := "own art" if sprite.has_frames(pn) else ("skipped" if sprite.is_optional(pn) else "stand-in")
		pose_o.add_item("%s (%s)" % [pn, note])
	pose_o.select(chosen)
	preview.play(SpriteDefs.POSES[chosen])


func _heading(text: String) -> void:
	var l := Label.new()
	l.text = text
	form.add_child(l)


func _row(text: String, c: Control) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 150
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(c)
	form.add_child(h)


func _spin(value: int, low: int, high: int, changed: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = low
	s.max_value = high
	s.value = value
	s.value_changed.connect(func(v): changed.call(int(v)))
	return s


## A dropdown of {value: label}. A value it does not list is shown as it is, so nothing changes unseen.
func _choice(items: Dictionary, value: String, changed: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.clip_text = true
	o.fit_to_longest_item = false
	var keys := items.keys()
	if not keys.has(value):
		keys.append(value)
	for k in keys:
		o.add_item(str(items.get(k, "%s (unknown)" % k)))
	o.select(keys.find(value))
	o.item_selected.connect(func(i): changed.call(keys[i]))
	return o


func _button(parent: Control, text: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(pressed)
	parent.add_child(b)
	return b
