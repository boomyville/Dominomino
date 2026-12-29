extends Control
## Effect viewer (dev tool): title screen > Developer > Effect viewer. Plays each effect in scenes/fx on a loop and lists
## the dominoes whose animation uses it. The list shows how many, unused effects first.

const Dominoes = preload("res://scripts/dominoes.gd")
const FxLibrary = preload("res://scripts/anim/fx_library.gd")
const AnimStudio = preload("res://scripts/anim_studio.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")
const Templates = preload("res://scripts/anim/templates.gd")

var list := ItemList.new()
var picture := TextureRect.new()
var info := Label.new()
var used := ItemList.new()
var frames: SpriteFrames
var anim := ""
var time := 0.0


static func open_over(tree: SceneTree) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 121
	var viewer: Control = load("res://scripts/fx_viewer.gd").new()
	layer.add_child(viewer)
	tree.root.add_child(layer)
	return viewer


## Names of the dominoes with an ["fx", fx_name] step anywhere in their row (fast steps and levels too).
static func dominoes_using(fx_name: String) -> Array:
	var out := []
	for row in Dominoes.CATALOGUE:
		var now: Dictionary = row
		if AnimStudio.saved.has(str(row.name)):     # saved in the studio since the game started
			now = row.duplicate()
			now["animation"] = AnimStudio.saved[str(row.name)]
		if _uses(now, fx_name):
			out.append(str(row.name))
	return out


static func _uses(value, fx_name: String) -> bool:
	if Templates.is_ref(value):
		value = Templates.steps_of(value)
	if value is Array and value.size() > 1 and value[0] is String and value[0] == "fx" and str(value[1]) == fx_name:
		return true
	var inside: Array = value.values() if value is Dictionary else (value if value is Array else [])
	return inside.any(func(v): return _uses(v, fx_name))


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

	list.custom_minimum_size.x = 220
	list.item_selected.connect(show_effect)
	columns.add_child(list)

	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(middle)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(picture)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(info)

	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 240
	columns.add_child(right)
	var heading := Label.new()
	heading.text = "Used by"
	right.add_child(heading)
	used.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(used)
	var back := Button.new()
	back.text = "Close"
	back.pressed.connect(close)
	right.add_child(back)

	var rows := []                      # [dominoes using it, name]: sorts the least used to the top
	for f in ResourceLoader.list_directory(FxLibrary.DIR):
		if f.ends_with(".tres"):
			rows.append([dominoes_using(f.get_basename()).size(), f.get_basename()])
	rows.sort()
	for r in rows:
		var at := list.add_item("%s (%d)%s" % [r[1], r[0], "  UNUSED" if r[0] == 0 else ""])
		list.set_item_metadata(at, r[1])
	if list.item_count > 0:
		list.select(0)
		show_effect(0)
	list.grab_focus()


func show_effect(i: int) -> void:
	var fx_name: String = list.get_item_metadata(i)
	frames = FxLibrary.frames(fx_name)
	anim = FxLibrary.anim_name(frames)
	time = 0.0
	picture.texture = null
	info.text = "No frames yet" if anim == "" else "%d frames, %d fps, %.2f s" % [
			frames.get_frame_count(anim), int(frames.get_animation_speed(anim)), FxLibrary.length(frames, anim)]
	used.clear()
	for domino in dominoes_using(fx_name):
		used.add_item(domino)
	if used.item_count == 0:
		used.add_item("(no domino)")


func _process(delta: float) -> void:
	if anim == "":
		return
	time = fmod(time + delta, FxLibrary.length(frames, anim) + 0.4)    # a short gap between loops
	picture.texture = FxLibrary.frame_at(frames, anim, time) if time < FxLibrary.length(frames, anim) else null


func close() -> void:
	get_parent().queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
