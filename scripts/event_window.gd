extends Control
## The event screen (scenes/event_window.tscn, see events.gd): a splash picture over the whole screen, your bust on the left, the
## bust of an NPC on the right if the event has one, and a dialogue box at the bottom. The box shows the description first (click
## Continue), then the pages of the conversation if there are any, and last the options. ask() returns the index of the
## option you clicked and leaves the screen open: the rewards of the option open over it, then Game asks for close().

signal chosen(index)
signal _next

const PLAYER_BUST := "res://images/event_art/player_bust.png"
const DEADLY := Color(1.0, 0.25, 0.25)       # the colour of an option that would kill you

@onready var splash: TextureRect = %Splash
@onready var player_bust: TextureRect = %PlayerBust
@onready var npc_bust: TextureRect = %NpcBust
@onready var title_l: Label = %Title
@onready var text_l: Label = %Text
@onready var options_box: VBoxContainer = %Options
@onready var continue_b: Button = %ContinueButton

var option_buttons: Array = []       # one Button per option, while the options are shown
var _picked := false


func _ready() -> void:
	visible = false
	continue_b.pressed.connect(func(): _next.emit())


## Show the event (game.event) and run its pages. Returns the index of the option you took. first: the description (and the
## conversation) come first; asking again (after an option that leads to a new choice) shows what happened (event.say) and the
## options as they are now.
func ask(game, first: bool = true) -> int:
	var ev: Dictionary = game.event
	_picked = false
	_clear_options()
	if first:
		splash.texture = _load("res://images/event_art/%s.png" % ev.splash)
		var own: String = game.hero().bust_path()      # your class's bust, else the plain one
		player_bust.texture = _load(own if ResourceLoader.exists(own) else PLAYER_BUST)
		npc_bust.texture = _load("res://images/event_art/%s_bust.png" % ev.npc) if str(ev.npc) != "" else null
		npc_bust.visible = npc_bust.texture != null
	title_l.text = str(ev.title)
	visible = true
	if first:
		var pages: Array = [{"text": ev.text}]
		pages.append_array(ev.talk)            # the conversation: pages of {text} (the tree with decisions comes later)
		for p in pages:
			text_l.text = str(p.text)
			continue_b.visible = true
			await _next
	else:
		text_l.text = str(ev.get("say", ""))
	continue_b.visible = false
	_show_options(ev.options)
	var c: int = await chosen
	return c


## Tell what happened and wait for Continue (the screen stays: Game closes it).
func say(text: String) -> void:
	_clear_options()
	text_l.text = text
	continue_b.visible = true
	await _next
	continue_b.visible = false


func close() -> void:
	_clear_options()
	visible = false


func _show_options(options: Array) -> void:
	_clear_options()
	for i in options.size():
		var o: Dictionary = options[i]
		var b := Button.new()
		b.text = str(o.name)
		b.custom_minimum_size = Vector2(0, 32)
		if bool(o.get("lethal", false)):
			for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
				b.add_theme_color_override(k, DEADLY)
		b.pressed.connect(_on_option.bind(i))
		options_box.add_child(b)
		var l := Label.new()
		l.text = str(o.text)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.modulate = Color(1, 1, 1, 0.8)
		if bool(o.get("lethal", false)):
			l.modulate = Color.WHITE
			l.add_theme_color_override("font_color", DEADLY)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		options_box.add_child(l)
		option_buttons.append(b)


func _on_option(i: int) -> void:
	if _picked:
		return
	_picked = true
	for b in option_buttons:
		b.disabled = true
	chosen.emit(i)


func _clear_options() -> void:
	option_buttons.clear()
	for c in options_box.get_children():
		options_box.remove_child(c)
		c.queue_free()


func _load(path: String):
	if ResourceLoader.exists(path):
		var t = load(path)
		if t is Texture2D:
			return t
	return null
