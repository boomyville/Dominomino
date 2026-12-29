extends Control
## The animation studio's effect browser: every effect of scenes/fx as a moving picture, which dominoes use it, and its speed.
## "Use this effect" hands the name back to the studio (chosen).

const FxLibrary = preload("res://scripts/anim/fx_library.gd")
const Actions = preload("res://scripts/anim/actions.gd")
const Templates = preload("res://scripts/anim/templates.gd")

const COLUMNS := 6
const TILE := Vector2(106, 112)
const USED := Color(1.0, 0.85, 0.35)
const FILTERS := ["All effects", "Not used yet", "Used"]

signal chosen(fx_name: String)

var usage := {}                  # effect -> names of the dominoes that play it
var selected := ""
var tiles := {}                  # effect -> its Button
var search_e := LineEdit.new()
var filter_o := OptionButton.new()
var count_l := Label.new()
var grid := GridContainer.new()
var big := TextureRect.new()
var name_l := Label.new()
var info_l := Label.new()
var used_l := Label.new()
var fps_s := SpinBox.new()
var fps_b := Button.new()
var at_o := OptionButton.new()
var y_s := SpinBox.new()
var flip_c := CheckBox.new()
var place_b := Button.new()
var use_b := Button.new()
var note_l := Label.new()


## Every effect file, by name.
static func effects() -> PackedStringArray:
	var out := PackedStringArray()
	for f in ResourceLoader.list_directory(FxLibrary.DIR):
		if f.ends_with(".tres"):
			out.append(f.get_basename())
	return out


## The effects the steps of one sequence play.
static func in_steps(steps: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for s in steps:
		if Actions.step_name(s) == "fx":
			var arg = Actions.step_arg(s)
			if arg != null and str(arg) != "":
				out.append(str(arg))
	return out


## Who plays what, from the rows of dominoes.json (normal and fast sequences).
static func usage_of(rows: Array) -> Dictionary:
	var out := {}
	for row in rows:
		for key in ["animation", "animation_fast"]:
			for fx in in_steps(Templates.steps_of(row.get(key, []))):
				if not out.has(fx):
					out[fx] = []
				if not out[fx].has(str(row.name)):
					out[fx].append(str(row.name))
	return out


static func used_text(names: Array) -> String:
	return "Not used yet." if names.is_empty() else "Used by: " + ", ".join(PackedStringArray(names))


## The part of each frame that anything is ever drawn in, so small art in a big cell can be seen: one texture per frame.
## (All frames get the same box, so the movement stays.) Frames that are not cut from a sheet are shown whole.
static func cropped(sf: SpriteFrames, anim: String) -> Array:
	var whole := []
	var sheets := {}
	var box := Rect2i()
	for i in sf.get_frame_count(anim):
		var tex := sf.get_frame_texture(anim, i)
		whole.append(tex)
		if not tex is AtlasTexture:
			return _whole(sf, anim)
		if not sheets.has(tex.atlas):
			var img: Image = tex.atlas.get_image()
			if img == null:
				return _whole(sf, anim)
			if img.is_compressed():
				img.decompress()
			sheets[tex.atlas] = img
		var used: Rect2i = sheets[tex.atlas].get_region(Rect2i(tex.region)).get_used_rect()
		if used.has_area():
			box = used if not box.has_area() else box.merge(used)
	if not box.has_area():
		return whole
	var out := []
	for tex in whole:
		var part := AtlasTexture.new()
		part.atlas = tex.atlas
		part.region = Rect2(tex.region.position + Vector2(box.position), box.size)
		out.append(part)
	return out


static func _whole(sf: SpriteFrames, anim: String) -> Array:
	var out := []
	for i in sf.get_frame_count(anim):
		out.append(sf.get_frame_texture(anim, i))
	return out


## Write a new speed into an effect's file (only its "speed" lines change). "" = done, else what went wrong.
static func save_speed(path: String, fps: float) -> String:
	var text := FileAccess.get_file_as_string(path)
	var re := RegEx.create_from_string("\"speed\": [0-9.]+")
	if re.search(text) == null:
		return "No speed found in " + path
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "Could not write " + path
	f.store_string(re.sub(text, "\"speed\": %s" % str(float(fps)), true))
	return ""


## Write an effect's own placing (FxLibrary.placing) into its file. "" = done, else what went wrong.
static func save_placing(path: String, at: String, y: float, flip: bool) -> String:
	var text := FileAccess.get_file_as_string(path)
	var start := text.find("\n[resource]\n")
	if start < 0:
		return "No [resource] section in " + path
	var body := RegEx.create_from_string("metadata/(position|y_offset|flip) = [^\n]*\n").sub(text.substr(start), "", true)
	body = body.strip_edges(false, true) + "\n"
	if at != "center":
		body += "metadata/position = \"%s\"\n" % at
	if y != 0.0:
		body += "metadata/y_offset = %s\n" % str(float(y))
	if flip:
		body += "metadata/flip = true\n"
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "Could not write " + path
	f.store_string(text.substr(0, start) + body)
	return ""


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := PanelContainer.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var solid := ColorRect.new()
	solid.color = preload("res://scripts/ui_themes.gd").pal().clear
	bg.add_child(solid)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 10)
	bg.add_child(split)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(left)
	var bar := HBoxContainer.new()
	left.add_child(bar)
	search_e.placeholder_text = "search by effect or domino name"
	search_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_e.text_changed.connect(func(_t): _filter())
	bar.add_child(search_e)
	for f in FILTERS:
		filter_o.add_item(f)
	filter_o.item_selected.connect(func(_i): _filter())
	bar.add_child(filter_o)
	bar.add_child(count_l)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	grid.columns = COLUMNS
	scroll.add_child(grid)

	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 250
	split.add_child(side)
	name_l.theme_type_variation = &"HeadingText"
	side.add_child(name_l)
	big.custom_minimum_size = Vector2(240, 240)
	big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	side.add_child(big)
	side.add_child(info_l)
	var speed := HBoxContainer.new()
	side.add_child(speed)
	var l := Label.new()
	l.text = "FPS"
	speed.add_child(l)
	fps_s.min_value = 1
	fps_s.max_value = 120
	fps_s.value_changed.connect(_try_speed)
	speed.add_child(fps_s)
	fps_b.text = "Save speed"
	fps_b.tooltip_text = "Changes the effect file: every domino that uses it plays at this speed"
	fps_b.pressed.connect(_save_fps)
	speed.add_child(fps_b)
	var placing := HBoxContainer.new()
	side.add_child(placing)
	for p in FxLibrary.POSITIONS:
		at_o.add_item(p)
	at_o.tooltip_text = "Where on the character it plays"
	placing.add_child(at_o)
	var yl := Label.new()
	yl.text = "Y"
	placing.add_child(yl)
	y_s.min_value = -400
	y_s.max_value = 400
	y_s.tooltip_text = "Pixels lower (negative: higher)"
	placing.add_child(y_s)
	var under := HBoxContainer.new()
	side.add_child(under)
	flip_c.text = "Mirror"
	under.add_child(flip_c)
	place_b.text = "Save placing"
	place_b.tooltip_text = "Changes the effect file: every domino that uses it plays it there"
	place_b.pressed.connect(_save_placing)
	under.add_child(place_b)
	used_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	used_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	used_l.clip_text = true
	side.add_child(used_l)
	note_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(note_l)
	use_b.text = "Use this effect"
	use_b.pressed.connect(func():
		visible = false
		chosen.emit(selected))
	side.add_child(use_b)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(func(): visible = false)
	side.add_child(back)


## current: the effect to show first ("" = the first one).
func open(new_usage: Dictionary, current: String = "") -> void:
	usage = new_usage
	visible = true
	if tiles.is_empty():
		for fx in effects():
			_tile(fx)
	for fx in tiles:
		var label: Label = tiles[fx].get_meta("label")
		var n: int = usage.get(fx, []).size()
		label.text = fx if n == 0 else "%s (%d)" % [fx, n]
		label.modulate = Color.WHITE if n == 0 else USED
		tiles[fx].tooltip_text = "%s\n%s" % [fx, used_text(usage.get(fx, []))]
	_filter()
	select(current if tiles.has(current) else str(tiles.keys()[0]) if not tiles.is_empty() else "")


func _tile(fx: String) -> void:
	var b := Button.new()
	b.custom_minimum_size = TILE
	b.clip_contents = true
	b.pressed.connect(select.bind(fx))
	var pic := TextureRect.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.position = Vector2(4, 3)
	pic.size = Vector2(TILE.x - 8, TILE.y - 24)
	b.add_child(pic)
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = Vector2(3, TILE.y - 21)
	label.size = Vector2(TILE.x - 6, 18)
	label.clip_text = true
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(label)
	b.set_meta("pic", pic)
	b.set_meta("label", label)
	var sf := FxLibrary.frames(fx)
	b.set_meta("frames", sf)
	var anim := FxLibrary.anim_name(sf)
	b.set_meta("anim", anim)
	var shown: SpriteFrames = null            # a copy with the empty border cut off, only for these pictures
	if anim != "":
		shown = SpriteFrames.new()
		if not shown.has_animation("play"):
			shown.add_animation("play")
		var parts := cropped(sf, anim)
		for i in parts.size():
			shown.add_frame("play", parts[i], sf.get_frame_duration(anim, i))
		shown.set_animation_speed("play", sf.get_animation_speed(anim))
	b.set_meta("shown", shown)
	grid.add_child(b)
	tiles[fx] = b


func _filter() -> void:
	var want := search_e.text.strip_edges().to_lower()
	var shown := 0
	var unused := 0
	for fx in tiles:
		var names: Array = usage.get(fx, [])
		if names.is_empty():
			unused += 1
		var ok: bool = want == "" or (fx + " " + " ".join(PackedStringArray(names))).to_lower().contains(want)
		if filter_o.selected == 1:
			ok = ok and names.is_empty()
		elif filter_o.selected == 2:
			ok = ok and not names.is_empty()
		tiles[fx].visible = ok
		if ok:
			shown += 1
	count_l.text = "%d shown, %d unused" % [shown, unused]


func select(fx: String) -> void:
	selected = fx
	note_l.text = ""
	use_b.disabled = fx == ""
	if fx == "":
		return
	name_l.text = fx
	used_l.text = used_text(usage.get(fx, []))
	var sf: SpriteFrames = tiles[fx].get_meta("frames")
	var anim: String = tiles[fx].get_meta("anim")
	fps_b.disabled = anim == "" or not OS.has_feature("editor")
	fps_s.editable = anim != ""
	if anim != "":
		fps_s.set_value_no_signal(sf.get_animation_speed(anim))
	var own := FxLibrary.placing(sf)
	at_o.select(maxi(0, FxLibrary.POSITIONS.find(own.at)))
	y_s.set_value_no_signal(own.y)
	flip_c.set_pressed_no_signal(own.flip)
	place_b.disabled = anim == "" or not OS.has_feature("editor")
	_info()


func _info() -> void:
	var sf: SpriteFrames = tiles[selected].get_meta("frames")
	var anim: String = tiles[selected].get_meta("anim")
	info_l.text = "No frames yet: a plain shape." if anim == "" else "%d frames, %.2f s" % [sf.get_frame_count(anim),
			FxLibrary.length(sf, anim)]


## Show the new speed at once; the file only changes with "Save speed".
func _try_speed(v: float) -> void:
	var anim: String = tiles[selected].get_meta("anim")
	if anim != "":
		tiles[selected].get_meta("frames").set_animation_speed(anim, v)
		tiles[selected].get_meta("shown").set_animation_speed("play", v)
		_info()


func _save_fps() -> void:
	var problem := save_speed(FxLibrary.path(selected), fps_s.value)
	note_l.text = "Speed saved. Check git diff." if problem == "" else problem


func _save_placing() -> void:
	var at: String = FxLibrary.POSITIONS[at_o.selected]
	var problem := save_placing(FxLibrary.path(selected), at, y_s.value, flip_c.button_pressed)
	if problem == "":                       # the loaded effect follows its file
		var sf: SpriteFrames = tiles[selected].get_meta("frames")
		sf.set_meta("position", at)
		sf.set_meta("y_offset", y_s.value)
		sf.set_meta("flip", flip_c.button_pressed)
	note_l.text = "Placing saved. Check git diff." if problem == "" else problem


func _process(_delta: float) -> void:
	if not visible:
		return
	var now := float(Time.get_ticks_msec()) / 1000.0
	for fx in tiles:
		var b: Button = tiles[fx]
		var anim: String = b.get_meta("anim")
		if anim == "" or not b.visible:
			continue
		var sf: SpriteFrames = b.get_meta("shown")
		var tex := FxLibrary.frame_at(sf, "play", fmod(now, FxLibrary.length(sf, "play") + 0.3))   # loops, with a short rest
		b.get_meta("pic").texture = tex
		if fx == selected:
			big.texture = tex
	if selected != "" and tiles[selected].get_meta("anim") == "":
		big.texture = null
