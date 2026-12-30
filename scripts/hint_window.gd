extends PanelContainer
## The hint window: the best way to play this turn, four ways (scripts/solver/solver.gd). The solver works a little every
## frame while the window is open. First the answers for this turn alone appear, then they are refined by looking ahead.

signal closed

const BigWindow = preload("res://scripts/big_window.gd")
const InfoTabs = preload("res://scripts/info_tabs.gd")
var info_tabs := InfoTabs.new()
signal show_pressed(steps: Array)

const Solver = preload("res://scripts/solver/solver.gd")
const ScrollPager = preload("res://scripts/scroll_pager.gd")
const Search = preload("res://scripts/solver/search.gd")
const Glossary = preload("res://scripts/glossary.gd")
const Settings = preload("res://scripts/settings.gd")

const FRAME_MS := 25
const HEADINGS := {
	"balanced": "Balanced: hurt, stay safe, set up",
	"attack": "Attack: most damage now",
	"defend": "Defence: lose the least",
	"tempo": "Tempo: most energy and dominoes",
}

var solver = null      # the solver of the tab that is showing (solvers[horizon])
var status_l: Label
var cards := {}        # mode -> {text: Label, show: Button, steps: Array}
var game = null        # the real battle the answers are for
var horizon := 1       # the tab that is showing: 1, 3 or 5 turns
var tab_buttons := {}  # horizon -> Button
var foresight_b: CheckButton
var solvers := {}      # horizon -> Solver: a tab starts working the first time it is shown, and keeps what it has found
var results := {}      # horizon -> {answers, quick}


func _ready() -> void:
	visible = false
	custom_minimum_size = BigWindow.SIZE
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	box.add_child(info_tabs)
	var header := HBoxContainer.new()
	box.add_child(header)
	var title := Label.new()
	title.text = "HINT"
	title.theme_type_variation = &"HeadingText"
	header.add_child(title)
	status_l = Label.new()
	status_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(status_l)
	var close_b := Button.new()
	close_b.text = "Close"
	close_b.custom_minimum_size = Vector2(90, 30)
	close_b.pressed.connect(close)
	header.add_child(close_b)
	var tabs := HBoxContainer.new()
	box.add_child(tabs)
	var group := ButtonGroup.new()
	for h in Solver.HORIZONS:
		var b := Button.new()
		b.text = "%d turn outlook" % h
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(150, 28)
		b.pressed.connect(func(): _select(h))
		tabs.add_child(b)
		tab_buttons[h] = b
	tab_buttons[1].button_pressed = true
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(gap)
	foresight_b = CheckButton.new()
	foresight_b.text = "Foresight"
	foresight_b.tooltip_text = "The hint knows what the game will do: the next draws, every random roll and the enemy's plans. Plans are then exact, with no guessing."
	foresight_b.button_pressed = Settings.hint_foresight
	foresight_b.toggled.connect(_foresight_toggled)
	tabs.add_child(foresight_b)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(grid)
	for mode in Solver.MODES:
		grid.add_child(_card(mode))


func _card(mode: String) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(446, 160)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var head := Label.new()
	head.text = HEADINGS[mode]
	head.theme_type_variation = &"HeadingText"
	box.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	ScrollPager.attach(scroll)
	var text := Label.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scroll.add_child(text)
	var show_b := Button.new()
	show_b.text = "Show on board"
	show_b.pressed.connect(func():
		var steps: Array = cards[mode].steps
		close()
		show_pressed.emit(steps))
	box.add_child(show_b)
	cards[mode] = {"text": text, "show": show_b, "steps": []}
	return panel


func open(real_game) -> void:
	game = real_game
	_forget()
	foresight_b.set_pressed_no_signal(Settings.hint_foresight)
	_select(horizon)
	visible = true


func close() -> void:
	solvers.clear()
	results.clear()
	solver = null
	visible = false
	closed.emit()


## Throw away every answer (the battle or the Foresight switch changed): each tab starts again when it is shown.
func _forget() -> void:
	solvers.clear()
	results.clear()
	solver = null


func _foresight_toggled(on: bool) -> void:
	Settings.hint_foresight = on
	Settings.save()
	_forget()
	_select(horizon)


## Show a tab. One that has not been looked at yet starts working now; one that was looked at before shows what it found
## (and, if it was not finished, carries on).
func _select(h: int) -> void:
	horizon = h
	tab_buttons[h].set_pressed_no_signal(true)
	if game == null:
		return
	if not solvers.has(h):
		var s = Solver.new()
		s.begin(game, h, Settings.hint_foresight)
		solvers[h] = s
		results[h] = {"quick": false, "shown": false}
		for mode in cards:
			cards[mode].text.text = "..."
			cards[mode].show.disabled = true
			cards[mode].steps = []
	solver = solvers[h]
	if results[h].shown:
		_fill(results[h].answers, not solver.done)
	else:
		for mode in cards:
			cards[mode].text.text = "..."
			cards[mode].show.disabled = true
			cards[mode].steps = []
	status_l.text = "Done" if solver.done else solver.progress


func _process(_delta: float) -> void:
	if not visible or solver == null or solver.done:
		return
	if solver.step(FRAME_MS):
		status_l.text = "Done"
		results[horizon]["answers"] = solver.results()
		results[horizon]["shown"] = true
		_fill(results[horizon].answers, false)
		return
	status_l.text = solver.progress
	if not results[horizon].quick and solver.searched():
		results[horizon]["quick"] = true
		results[horizon]["answers"] = solver.results()
		results[horizon]["shown"] = true
		_fill(results[horizon].answers, true)


func _fill(answers: Dictionary, quick: bool) -> void:
	for mode in cards:
		var plan = answers.get(mode)
		if plan == null:
			continue
		cards[mode].steps = plan.steps
		cards[mode].show.disabled = plan.steps.is_empty()
		cards[mode].text.text = describe(plan, quick, Settings.hint_foresight)


## "12" or "9-15 (usually 12)" when other draws or rolls change it.
static func _number(m: Dictionary, key: String) -> String:
	if m.has(key + "_lo") and m[key + "_lo"] != m[key + "_hi"]:
		return "%d-%d (usually %d)" % [m[key + "_lo"], m[key + "_hi"], m[key]]
	return str(m[key])


## "Fury +3, Burn +4": the status changes of one side (change: {status id: change}). Empty if nothing changed.
static func status_text(change: Dictionary) -> String:
	var parts := PackedStringArray()
	var ids := change.keys()
	ids.sort()
	for id in ids:
		var name: String = Glossary.ENTRIES[id].name if Glossary.ENTRIES.has(id) else str(id).capitalize()
		parts.append("%s %s%d" % [name, "+" if change[id] > 0 else "", change[id]])
	return ", ".join(parts)


## "You: Fury +3.  Enemy: Burn +4." for a turn, or "" when no status changed.
static func changes_text(pl_change: Dictionary, foe_change: Dictionary) -> String:
	var parts := PackedStringArray()
	if not pl_change.is_empty():
		parts.append("You: %s." % status_text(pl_change))
	if not foe_change.is_empty():
		parts.append("Enemy: %s." % status_text(foe_change))
	return "  ".join(parts)


static func describe(plan: Dictionary, quick: bool = false, peek: bool = false) -> String:
	var m: Dictionary = plan.m
	var lines := PackedStringArray()
	lines.append("Deal %s damage.  Take %s HP." % [_number(m, "dealt"), _number(m, "taken")])
	if m.dead:
		lines.append("WARNING: you can be defeated.")
	elif m.won:
		lines.append("Wins the battle!")
	if m.lives > 0:
		lines.append("Costs %d li%s." % [m.lives, "fe" if m.lives == 1 else "ves"])
	lines.append("Energy %d, dominoes %d, blocked %d, shield left %d%s." % [m.spent, m.played, m.blocked, m.shield,
			", healed %d" % m.healed if m.healed > 0 else ""])
	var changes := changes_text(m.get("pl_change", {}), m.get("foe_change", {}))
	if changes != "":
		lines.append("Statuses at the end of the turn. " + changes)
	if plan.has("outlook") and not m.won:
		var kind := "known" if peek else "guess"
		for i in plan.outlook.size():
			var o: Dictionary = plan.outlook[i]
			var line := "Turn %d (%s): deal %d, take %d." % [i + 2, kind, o.dealt, o.taken]
			if o.dead:
				line += " You can be defeated."
			elif o.won:
				line += " Wins the battle."
			var oc := changes_text(o.pl_change, o.foe_change)
			if oc != "":
				line += " " + oc
			lines.append(line)
	elif plan.has("next_dealt") and not m.won:
		lines.append("Next turn (guess): deal %d, take %d." % [plan.next_dealt, plan.next_taken])
	for i in plan.steps.size():
		var s: Dictionary = plan.steps[i]
		var choose := ""
		if not s.choices.is_empty():
			choose = ", choose %s" % ", ".join(s.choices)
		lines.append("%d. %s %s (cost %d)%s" % [i + 1, s.name, s.pips, s.cost, choose])
	if plan.steps.is_empty():
		lines.append("Play nothing, just end the turn.")
	elif not m.won:
		lines.append("Then end the turn.")
	if m.random:
		lines.append("Has random parts: draws or rolls can change this. Ask again after them.")
	if quick:
		lines.append("(This turn only so far, still looking ahead.)")
	return "\n".join(lines)
