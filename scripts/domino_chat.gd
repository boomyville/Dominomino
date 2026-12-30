extends CanvasLayer
## Developer > Domino chatbot: type what you want, a small local model (Ollama) answers, DominoAI turns the answer into
## a dominoes.json row, and "Open in creator" shows it in "Create a domino", where Try it and Save already live.

const UiThemes = preload("res://scripts/ui_themes.gd")
const DominoAI = preload("res://scripts/ai/domino_ai.gd")
const Dialog = preload("res://scripts/ai/domino_dialog.gd")
const Ollama = preload("res://scripts/ai/ollama_client.gd")
const Dominoes = preload("res://scripts/dominoes.gd")

const DEFAULT_MODEL := "hf.co/qvac/BotPsy-0.8B-GGUFs:Q8_0"
const SETTINGS := "user://domino_chat.cfg"
const TRIES := 3

var client
var model_e: LineEdit
var status_l: Label
var download_b: Button
var bar: ProgressBar
var log_l: RichTextLabel
var input_e: LineEdit
var send_b: Button
var creator_b: Button
var _game
var _job := ""          # "check", "pull" or "chat"
var _models := []
var _messages := []
var _answer := ""
var _tries := 0
var _draft := {}        # the last row the model made (not saved)
var _replaces := ""     # the catalogue domino it changes ("" a new one)
var _target := {}
var _target_name := ""
var _pending: Array = []      # requests that did not give a domino yet: they are sent along with the next one
var _said := {}
var _dialog = Dialog.new()


static func open_over(tree: SceneTree, game = null):
	var w = tree.root.get_node_or_null("DominoChat")
	if w == null:
		w = load("res://scripts/domino_chat.gd").new()
		tree.root.add_child(w)
	w._game = game
	w.visible = true
	w.input_e.grab_focus()
	w.check()
	return w


func _init() -> void:
	name = "DominoChat"
	layer = 120          # under the creator (121), which opens over it
	var holder := Control.new()
	holder.theme = UiThemes.build()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	holder.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := Label.new()
	title.text = "Domino chatbot"
	title.theme_type_variation = &"HeadingText"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("Clear", clear))
	head.add_child(_button("Close", close))
	var model_row := HBoxContainer.new()
	box.add_child(model_row)
	model_e = LineEdit.new()
	model_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	model_e.tooltip_text = "Any Ollama model name. Press Enter to use it."
	model_e.text = _load_model()
	model_e.text_submitted.connect(func(_t):
		_save_model()
		check())
	model_row.add_child(model_e)
	model_row.add_child(_button("Check", check))
	download_b = _button("Download model", download)
	download_b.visible = false
	model_row.add_child(download_b)
	status_l = Label.new()
	status_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status_l)
	bar = ProgressBar.new()
	bar.visible = false
	box.add_child(bar)
	log_l = RichTextLabel.new()
	log_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_l.scroll_following = true
	log_l.selection_enabled = true
	box.add_child(log_l)
	var row := HBoxContainer.new()
	box.add_child(row)
	input_e = LineEdit.new()
	input_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input_e.placeholder_text = "e.g. make Slash hit for 9  /  new rare skill: gain 6 shield and draw 2"
	input_e.text_submitted.connect(func(_t): submit())
	row.add_child(input_e)
	send_b = _button("Send", submit)
	row.add_child(send_b)
	creator_b = _button("Open in creator", open_in_creator)
	creator_b.tooltip_text = "Look at the domino, Try it and Save it"
	creator_b.disabled = true
	row.add_child(creator_b)
	client = Ollama.new()
	client.line.connect(_on_line)
	client.done.connect(_on_done)
	add_child(client)


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(64, 32)
	b.pressed.connect(action)
	return b


func _input(event: InputEvent) -> void:
	var creator = get_tree().root.get_node_or_null("DominoCreator")
	if visible and event.is_action_pressed("ui_cancel") and not (creator != null and creator.visible and creator.is_open()):
		close()
		get_viewport().set_input_as_handled()


func close() -> void:
	client.cancel()
	_job = ""
	bar.visible = false
	send_b.disabled = false
	visible = false


func clear() -> void:
	client.cancel()
	_job = ""
	_draft = {}
	_replaces = ""
	_pending = []
	_dialog.cancel()
	log_l.clear()
	creator_b.disabled = true
	send_b.disabled = false


func say(who: String, text: String) -> void:
	log_l.add_text("%s: %s\n" % [who, text])


func _load_model() -> String:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	return str(cfg.get_value("chat", "model", DEFAULT_MODEL))


func _save_model() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("chat", "model", model_e.text.strip_edges())
	cfg.save(SETTINGS)


## Is Ollama running, and does it have the model?
func check() -> void:
	if client.busy():
		return
	_job = "check"
	_models = []
	status_l.text = "Looking for Ollama..."
	client.send("/api/tags")


func download() -> void:
	_job = "pull"
	_save_model()
	download_b.disabled = true
	send_b.disabled = true
	bar.visible = true
	bar.value = 0
	client.send("/api/pull", {"model": model_e.text.strip_edges(), "stream": true})


func submit() -> void:
	var text := input_e.text.strip_edges()
	if text == "" or client.busy():
		return
	input_e.clear()
	say("You", text)
	var turn: Dictionary = _dialog.feed(text, Dominoes.CATALOGUE)
	if turn.has("say"):
		_pending = []
		say("Bot", turn.say)
		return
	if turn.has("build"):
		_build()
		return
	_pending.append(text)
	_pending = _pending.slice(-4)
	text = "\n".join(PackedStringArray(_pending))
	_said = DominoAI.stated(text)
	# a domino named in the request, else the last one made here
	var named := DominoAI.mentioned(text, Dominoes.CATALOGUE)
	if named.is_empty() or str(named.name) == str(_draft.get("name", "")):
		_target = _draft
		_target_name = _replaces
	else:
		_target = named
		_target_name = str(named.name)
	_messages = DominoAI.messages(text, _target)
	_tries = 0
	_ask()


## The dialog has everything for a new domino. Plain effects need no model.
func _build() -> void:
	_pending = []
	_target = {}
	_target_name = ""
	_said = _dialog.said.duplicate(true)
	var reply: Dictionary = _dialog.simple_reply()
	_tries = 0
	if reply.is_empty():
		_messages = DominoAI.messages(_dialog.model_request(), {})
		_ask()
		return
	_tries = TRIES             # there is no model to ask again
	_answer = JSON.stringify(reply)
	_read_answer()


func _ask() -> void:
	_job = "chat"
	_answer = ""
	_tries += 1
	send_b.disabled = true
	status_l.text = "Thinking..." if _tries == 1 else "Fixing a mistake (try %d of %d)..." % [_tries, TRIES]
	client.send("/api/chat", {"model": model_e.text.strip_edges(), "messages": _messages, "stream": false,
			"format": DominoAI.reply_schema(), "think": false, "options": {"temperature": 0.2, "num_ctx": 4096}})


func _on_line(data: Dictionary) -> void:
	match _job:
		"check":
			_models = data.get("models", []).map(func(m): return str(m.get("name", "")))
		"pull":
			status_l.text = "Download: " + str(data.get("status", ""))
			if float(data.get("total", 0)) > 0:
				bar.value = 100.0 * float(data.get("completed", 0)) / float(data.total)
		"chat":
			_answer += str(data.get("message", {}).get("content", ""))


func _on_done(error: String) -> void:
	var job := _job
	_job = ""
	send_b.disabled = false
	download_b.disabled = false
	bar.visible = false
	if error != "":
		status_l.text = error + (" Get it from https://ollama.com/download" if job == "check" else "")
		return
	match job:
		"check":
			var wanted := model_e.text.strip_edges()
			var have: bool = _models.has(wanted) or _models.has(wanted + ":latest")
			download_b.visible = not have
			status_l.text = "Ready." if have else "Ollama is running, but this model is not downloaded yet."
		"pull":
			check()
		"chat":
			_read_answer()


func _read_answer() -> void:
	var reply = DominoAI.corrected(JSON.parse_string(_answer), _said, _target)
	var got := DominoAI.apply(reply, _target)
	var new_name: bool = got.has("row") and str(got.row.name) != _target_name and Dominoes.index_of(str(got.row.name)) >= 0
	if new_name:
		got = {"error": "A domino called \"%s\" already exists: pick another name." % got.row.name}
	if got.has("error"):
		if _tries < TRIES:
			_messages.append({"role": "assistant", "content": _answer})
			_messages.append({"role": "user", "content": "That was wrong: %s. Reply with the corrected JSON." % got.error})
			_ask()
			return
		status_l.text = "Ready."
		say("Bot", "I could not make that. Last problem: " + got.error)
		if _dialog.active:
			_dialog.effect = ""
			_dialog.asking = "effect"
			say("Bot", Dialog.ASK.effect)
		return
	status_l.text = "Ready."
	if got.has("unsupported"):
		_pending.pop_back()
		_dialog.cancel()
		say("Bot", "Cannot do: " + got.unsupported)
		return
	_pending = []
	_dialog.cancel()
	_draft = got.row
	_replaces = _target_name if reply.action == "modify" else ""
	creator_b.disabled = false
	say("Bot", "%s %s (not saved yet)\n%s" % ["Changed" if _replaces != "" else "New domino", _draft.name,
			JSON.stringify(DominoAI.short_view(_draft))])
	if DominoAI.level_text(_draft) != "":
		say("Bot", DominoAI.level_text(_draft))


func open_in_creator() -> void:
	if _draft.is_empty():
		return
	load("res://scripts/domino_creator.gd").of(get_tree()).open_draft(_game, _draft, _replaces)
